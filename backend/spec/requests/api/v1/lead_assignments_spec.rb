require "rails_helper"

RSpec.describe "Distribuição de leads em lote", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdrs) { Array.new(2) { |i| create(:user, name: "SDR #{i}") }.sort_by(&:id) }

  before do
    add_member(org, user: manager, role: "sales_manager")
    sdrs.each { add_member(org, user: _1, role: "sdr") }
  end

  def leads(count, owner: nil) = within_tenant(org) { Array.new(count) { create(:lead, owner: owner) } }

  def team
    @team ||= within_tenant(org) { create(:team).tap { |t| sdrs.each { t.team_memberships.create!(user: _1) } } }
  end

  def assign(params) = post "/api/v1/leads/assignments", params: params, as: :json

  context "como gestor" do
    before { sign_in_to(org, manager) }

    it "reparte entre a equipe a partir do ponteiro do rodízio" do
      assign(lead_ids: leads(5).map(&:id), team_id: team.id)

      expect(response).to have_http_status(:ok)
      expect(data["assigned"]).to eq(5)
      expect(data["by_owner"]).to contain_exactly(
        { "user_id" => sdrs[0].id, "name" => sdrs[0].name, "count" => 3 },
        { "user_id" => sdrs[1].id, "name" => sdrs[1].name, "count" => 2 }
      )
      expect(team.reload.last_assigned_user_id).to eq(sdrs[0].id)
    end

    it "atribui a uma pessoa, com histórico por lead e um registro de auditoria" do
      records = leads(3) + leads(1, owner: sdrs[0])
      assign(lead_ids: records.map(&:id), owner_id: sdrs[0].id)

      expect(data["assigned"]).to eq(3)
      events = within_tenant(org) { HistoryEvent.where(action: "owner_changed") }
      expect(events.map { _1.metadata["via"] }).to eq(%w[bulk_assign] * 3)
      log = AuditLog.find_by!(action: "leads.bulk_assigned")
      expect(log.metadata).to include("count" => 3, "owner_id" => sdrs[0].id)
    end

    it "exige exatamente um destino", openapi: false do
      assign(lead_ids: leads(1).map(&:id), owner_id: sdrs[0].id, team_id: team.id)
      expect(response).to have_http_status(:unprocessable_content)
      assign(lead_ids: leads(1).map(&:id))
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "limita o lote a 500 leads", openapi: false do
      assign(lead_ids: Array.new(501) { SecureRandom.uuid }, owner_id: sdrs[0].id)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "recusa responsável suspenso", openapi: false do
      membership_of(sdrs[1], org).update!(status: "suspended")
      assign(lead_ids: leads(1).map(&:id), owner_id: sdrs[1].id)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "equipe sem elegíveis não atribui nada", openapi: false do
      empty = within_tenant(org) { create(:team) }
      assign(lead_ids: leads(2).map(&:id), team_id: empty.id)
      expect(response).to have_http_status(:unprocessable_content)
      expect(within_tenant(org) { Lead.where.not(owner_id: nil).count }).to eq(0)
    end

    it "não toca em nada se um lead for de outra organização", openapi: false do
      other_org = create_organization
      foreign = within_tenant(other_org) { create(:lead) }
      mine = leads(1).first
      assign(lead_ids: [ mine.id, foreign.id ], owner_id: sdrs[0].id)

      expect(response).to have_http_status(:not_found)
      expect(within_tenant(org) { mine.reload.owner_id }).to be_nil
    end
  end

  it "quem só vê o lead pela reunião não o distribui", openapi: false do
    leader = create(:user)
    within_tenant(org) do
      Membership.create!(user: leader,
        role: Role.create!(name: "SDR líder", permissions: %w[leads.read leads.manage leads.assign meetings.read meetings.manage]))
    end
    lead = leads(1, owner: sdrs[0]).first
    within_tenant(org) { create(:meeting, lead: lead, booked_by: sdrs[0], assigned_to: leader, scheduled_at: 1.day.from_now) }
    sign_in_to(org, leader)

    get "/api/v1/leads/#{lead.id}"
    expect(response).to have_http_status(:ok)
    assign(lead_ids: [ lead.id ], owner_id: leader.id)
    expect(response).to have_http_status(:not_found)
    expect(within_tenant(org) { lead.reload.owner_id }).to eq(sdrs[0].id)
  end

  it "SDR não distribui", openapi: false do
    sign_in_to(org, sdrs[0])
    assign(lead_ids: leads(1, owner: sdrs[0]).map(&:id), owner_id: sdrs[1].id)
    expect(response).to have_http_status(:forbidden)
  end
end
