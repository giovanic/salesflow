require "rails_helper"

RSpec.describe "Distribuição automática de leads", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdrs) { Array.new(2) { |i| create(:user, name: "SDR #{i}") }.sort_by(&:id) }
  let(:contact) { within_tenant(org) { create(:contact) } }

  before do
    add_member(org, user: manager, role: "sales_manager")
    sdrs.each { add_member(org, user: _1, role: "sdr") }
  end

  def default_team(members: sdrs, auto_assign: true)
    within_tenant(org) do
      create(:team, auto_assign: auto_assign).tap do |team|
        members.each { team.team_memberships.create!(user: _1) }
        org.update!(default_team: team)
      end
    end
  end

  context "no cadastro" do
    before { sign_in_to(org, manager) }

    it "entrega o lead ao próximo do rodízio e registra a origem no histórico" do
      default_team
      post "/api/v1/leads", params: { contact_id: contact.id, auto_assign: true, owner_id: manager.id }, as: :json

      expect(response).to have_http_status(:created)
      expect(data["owner"]["id"]).to eq(sdrs[0].id)
      expect(json["meta"]).to eq("auto_assign" => "assigned")
      created = within_tenant(org) { Lead.find(data["id"]).history_events.find_by!(action: "created") }
      expect(created.metadata).to eq("owner_id" => sdrs[0].id, "via" => "auto_assign")
      expect(within_tenant(org) { Lead.find(data["id"]).history_events.where(action: "owner_changed") }).to be_empty
    end

    it "cria sem responsável quando ninguém está elegível", openapi: false do
      default_team(members: [])
      post "/api/v1/leads", params: { contact_id: contact.id, auto_assign: true }, as: :json

      expect(response).to have_http_status(:created)
      expect(data["owner"]).to be_nil
      expect(json["meta"]).to eq("auto_assign" => "no_eligible_member")
    end

    it "cria sem responsável quando não há equipe padrão com distribuição ligada", openapi: false do
      default_team(auto_assign: false)
      post "/api/v1/leads", params: { contact_id: contact.id, auto_assign: true }, as: :json

      expect(data["owner"]).to be_nil
      expect(json["meta"]).to eq("auto_assign" => "no_eligible_member")
    end

    it "grava o tipo da etapa e o dono ao mudar de etapa" do
      lead = within_tenant(org) { create(:lead, contact: contact, owner: sdrs[0]) }
      won = within_tenant(org) { PipelineStage.find_by!(kind: "won") }
      patch "/api/v1/leads/#{lead.id}", params: { pipeline_stage_id: won.id }, as: :json

      expect(response).to have_http_status(:ok)
      event = within_tenant(org) { lead.history_events.find_by!(action: "stage_changed") }
      expect(event.metadata).to eq("to_kind" => "won", "owner_id" => sdrs[0].id)
    end

    it "grava o novo dono e a origem manual ao trocar o responsável" do
      lead = within_tenant(org) { create(:lead, contact: contact, owner: sdrs[0]) }
      patch "/api/v1/leads/#{lead.id}", params: { owner_id: sdrs[1].id }, as: :json

      event = within_tenant(org) { lead.history_events.find_by!(action: "owner_changed") }
      expect(event.metadata).to eq("owner_id" => sdrs[1].id, "via" => "manual")
    end
  end

  it "SDR sem leads.assign não aciona a distribuição", openapi: false do
    default_team
    sign_in_to(org, sdrs[0])
    post "/api/v1/leads", params: { contact_id: contact.id, auto_assign: true }, as: :json

    expect(response).to have_http_status(:forbidden)
    expect(json.dig("error", "details", "missing_permissions")).to eq([ "leads.assign" ])
  end

  context "na importação" do
    def import_leads(user, options)
      sign_in_to(org, user)
      rows = [ %w[Nome E-mail] ] + Array.new(4) { |i| [ "Pessoa #{i}", "pessoa#{i}@cliente.com.br" ] }
      post "/api/v1/data_imports", params: { kind: "leads", file: csv_upload(rows) }
      id = data["id"]
      patch "/api/v1/data_imports/#{id}", params: { mapping: data["mapping"],
        options: { legal_basis: "consent", **options } }, as: :json
      id
    end

    it "reparte as linhas sem responsável entre os elegíveis" do
      default_team
      id = import_leads(manager, auto_assign: true)
      expect(response).to have_http_status(:ok)
      perform_enqueued_jobs(only: DataImportJob) { post "/api/v1/data_imports/#{id}/start" }

      counts = within_tenant(org) { Lead.group(:owner_id).count }
      expect(counts).to eq(sdrs[0].id => 2, sdrs[1].id => 2)
    end

    it "recusa a opção sem leads.assign", openapi: false do
      default_team
      importer = create(:user)
      within_tenant(org) do
        role = Role.create!(name: "Importador", permissions: %w[leads.read leads.manage leads.import contacts.manage companies.manage])
        Membership.create!(user: importer, role: role)
      end
      import_leads(importer, auto_assign: true)
      expect(response).to have_http_status(:forbidden)
      expect(json.dig("error", "details", "missing_permissions")).to eq([ "leads.assign" ])
    end

    it "recusa distribuição automática junto com responsável padrão", openapi: false do
      default_team
      import_leads(manager, auto_assign: true, owner_id: sdrs[0].id)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json.dig("error", "details", "auto_assign")).to be_present
    end
  end
end
