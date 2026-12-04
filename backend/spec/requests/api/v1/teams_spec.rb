require "rails_helper"

RSpec.describe "Equipes", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdr1) { create(:user, name: "Ana SDR") }
  let(:sdr2) { create(:user, name: "Bruno SDR") }
  let(:viewer) { create(:user) }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr1, role: "sdr")
    add_member(org, user: sdr2, role: "sdr")
    add_member(org, user: viewer, role: "viewer")
  end

  def create_team(params)
    post "/api/v1/teams", params: params, as: :json
    expect(response).to have_http_status(:created), response.body
    data
  end

  context "como gestor" do
    before { sign_in_to(org, manager) }

    it "cria equipe padrão com distribuição automática e membros, com auditoria" do
      team = create_team(name: "SDR Sul", description: "Região Sul", manager_id: manager.id, auto_assign: true,
        default: true, members: [ { user_id: sdr1.id, receives_leads: true }, { user_id: sdr2.id, receives_leads: false } ])

      expect(team).to include("name" => "SDR Sul", "default" => true, "auto_assign" => true)
      expect(team["manager"]).to include("id" => manager.id)
      expect(team["members"].map { _1.slice("user_id", "receives_leads", "status") }).to contain_exactly(
        { "user_id" => sdr1.id, "receives_leads" => true, "status" => "active" },
        { "user_id" => sdr2.id, "receives_leads" => false, "status" => "active" }
      )
      expect(AuditLog.where(action: "team.created", auditable_id: team["id"])).to exist

      get "/api/v1/organization"
      expect(data["auto_assign_available"]).to be(true)

      get "/api/v1/teams"
      expect(data.map { _1["name"] }).to eq([ "SDR Sul" ])
    end

    it "não deixa a mesma pessoa em duas equipes", openapi: false do
      create_team(name: "Sul", members: [ { user_id: sdr1.id } ])
      post "/api/v1/teams", params: { name: "Norte", members: [ { user_id: sdr1.id } ] }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("validation_failed")
      expect(within_tenant(org) { Team.count }).to eq(1)
    end

    it "altera membros e registra antes e depois na auditoria" do
      team = create_team(name: "Sul", members: [ { user_id: sdr1.id } ])
      patch "/api/v1/teams/#{team['id']}", params: { name: "Sul 2", members: [ { user_id: sdr2.id } ] }, as: :json

      expect(response).to have_http_status(:ok)
      expect(data["members"].map { _1["user_id"] }).to eq([ sdr2.id ])
      log = AuditLog.find_by!(action: "team.updated", auditable_id: team["id"])
      expect(log.changeset["members"]).to eq([ [ sdr1.id ], [ sdr2.id ] ])
      expect(log.changeset["name"]).to eq([ "Sul", "Sul 2" ])
    end

    it "excluir a equipe padrão desliga a distribuição automática" do
      team = create_team(name: "Sul", auto_assign: true, default: true, members: [ { user_id: sdr1.id } ])
      delete "/api/v1/teams/#{team['id']}"

      expect(response).to have_http_status(:no_content)
      expect(org.reload.default_team_id).to be_nil
      expect(within_tenant(org) { TeamMembership.count }).to eq(0)
      expect(AuditLog.where(action: "team.destroyed")).to exist
      get "/api/v1/organization"
      expect(data["auto_assign_available"]).to be(false)
    end

    it "desmarca a equipe padrão" do
      team = create_team(name: "Sul", default: true)
      patch "/api/v1/teams/#{team['id']}", params: { default: false }, as: :json
      expect(data["default"]).to be(false)
      expect(org.reload.default_team_id).to be_nil
    end
  end

  it "leitor lista mas não cria", openapi: false do
    sign_in_to(org, viewer)
    get "/api/v1/teams"
    expect(response).to have_http_status(:ok)
    post "/api/v1/teams", params: { name: "X" }, as: :json
    expect(response).to have_http_status(:forbidden)
  end

  it "SDR não altera equipe", openapi: false do
    team = within_tenant(org) { create(:team) }
    sign_in_to(org, sdr1)
    patch "/api/v1/teams/#{team.id}", params: { name: "Invadida" }, as: :json
    expect(response).to have_http_status(:forbidden)
  end

  it "equipe de outra organização não existe", openapi: false do
    other_org = create_organization
    foreign = within_tenant(other_org) { create(:team) }
    sign_in_to(org, manager)
    get "/api/v1/teams/#{foreign.id}"
    expect(response).to have_http_status(:not_found)
    patch "/api/v1/teams/#{foreign.id}", params: { name: "X" }, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it "remover alguém da organização tira a pessoa da equipe", openapi: false do
    within_tenant(org) { create(:team).team_memberships.create!(user: sdr1) }
    sign_in_to(org, owner)
    delete "/api/v1/memberships/#{membership_of(sdr1, org).id}"

    expect(response).to have_http_status(:no_content)
    expect(within_tenant(org) { TeamMembership.exists?(user_id: sdr1.id) }).to be(false)
  end
end
