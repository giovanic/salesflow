require "rails_helper"

RSpec.describe "Leads", type: :request do
  let(:owner) { create(:user, name: "Olívia") }
  let!(:org) { create_organization(owner: owner) }
  let(:sdr) { create(:user, name: "Sofia SDR") }
  let(:other_sdr) { create(:user, name: "Sérgio SDR") }
  let(:manager) { create(:user, name: "Gustavo Gestor") }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
    add_member(org, user: manager, role: "sales_manager")
  end

  def stage(name) = within_tenant(org) { PipelineStage.find_by!(name: name) }

  context "como SDR" do
    before { sign_in_to(org, sdr) }

    it "cria lead com contato e empresa novos, fica responsável e o lead entra na primeira etapa" do
      post "/api/v1/leads", params: {
        contact: { name: "Carla Compras", email: "carla@cliente.com.br", legal_basis: "legitimate_interest" },
        company: { name: "Cliente SA", domain: "cliente.com.br" }, source: "LinkedIn", estimated_value: 15000.5,
        tags: [ "Inbound" ]
      }, as: :json

      expect(response).to have_http_status(:created)
      expect(data).to include("name" => "Carla Compras · Cliente SA", "status" => "open", "estimated_value" => 15000.5)
      expect(data["stage"]["name"]).to eq("Novo")
      expect(data["owner"]).to include("id" => sdr.id)
      expect(data["contact"]["email"]).to eq("carla@cliente.com.br")
      company_name = within_tenant(org) { Contact.find(data.dig("contact", "id")).company.name }
      expect(company_name).to eq("Cliente SA")
    end

    it "vê só os próprios leads (lista, detalhe e contagem por etapa)" do
      mine, others = within_tenant(org) { [ create(:lead, owner: sdr), create(:lead, owner: other_sdr) ] }

      get "/api/v1/leads"
      expect(data.map { _1["id"] }).to eq([ mine.id ])

      get "/api/v1/leads/#{others.id}"
      expect(response).to have_http_status(:not_found)
      patch "/api/v1/leads/#{others.id}", params: { notes: "invadido" }, as: :json
      expect(response).to have_http_status(:not_found)

      get "/api/v1/pipeline_stages"
      expect(data.find { _1["name"] == "Novo" }["leads_count"]).to eq(1)
    end

    it "não define nem troca o responsável sem leads.assign" do
      contact = within_tenant(org) { create(:contact) }
      post "/api/v1/leads", params: { contact_id: contact.id, owner_id: other_sdr.id }, as: :json
      expect(response).to have_http_status(:forbidden)
      expect(json.dig("error", "details", "missing_permissions")).to eq([ "leads.assign" ])

      lead = within_tenant(org) { create(:lead, owner: sdr) }
      patch "/api/v1/leads/#{lead.id}", params: { owner_id: other_sdr.id }, as: :json
      expect(response).to have_http_status(:forbidden)
      expect(within_tenant(org) { lead.reload.owner_id }).to eq(sdr.id)
    end

    it "move o lead entre etapas, exige motivo para desqualificar e registra no histórico" do
      lead = within_tenant(org) { create(:lead, owner: sdr) }

      patch "/api/v1/leads/#{lead.id}", params: { pipeline_stage_id: stage("Em contato").id }, as: :json
      expect(data["stage"]["name"]).to eq("Em contato")

      patch "/api/v1/leads/#{lead.id}", params: { pipeline_stage_id: stage("Desqualificado").id }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json.dig("error", "details", "lost_reason")).to be_present

      patch "/api/v1/leads/#{lead.id}",
        params: { pipeline_stage_id: stage("Desqualificado").id, lost_reason: "Sem orçamento" }, as: :json
      expect(data).to include("status" => "lost", "lost_reason" => "Sem orçamento")

      get "/api/v1/leads/#{lead.id}/history"
      stage_events = data.select { _1["action"] == "stage_changed" }.map { _1["changeset"] }
      expect(stage_events).to contain_exactly(
        { "stage" => [ "Novo", "Em contato" ] },
        { "stage" => [ "Em contato", "Desqualificado" ], "lost_reason" => "Sem orçamento" }
      )
    end

    it "não permite dois leads em andamento para o mesmo contato" do
      contact = within_tenant(org) { create(:lead, owner: sdr).contact }
      post "/api/v1/leads", params: { contact_id: contact.id }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json.dig("error", "details", "contact")).to be_present
    end

    it "não referencia contato de outra organização" do
      other = create_organization
      foreign = within_tenant(other) { create(:contact) }
      post "/api/v1/leads", params: { contact_id: foreign.id }, as: :json
      expect(response).to have_http_status(:not_found)
    end
  end

  context "como gestor" do
    before { sign_in_to(org, manager) }

    it "vê todos, atribui responsável (histórico) e filtra" do
      lead = within_tenant(org) { create(:lead, owner: sdr) }
      within_tenant(org) { create(:lead, owner: other_sdr) }

      get "/api/v1/leads"
      expect(data.size).to eq(2)

      patch "/api/v1/leads/#{lead.id}", params: { owner_id: other_sdr.id }, as: :json
      expect(data["owner"]["name"]).to eq("Sérgio SDR")
      get "/api/v1/leads/#{lead.id}/history"
      expect(data.first).to include("action" => "owner_changed", "changeset" => { "owner" => [ "Sofia SDR", "Sérgio SDR" ] })

      get "/api/v1/leads", params: { owner_id: other_sdr.id }
      expect(data.size).to eq(2)
      get "/api/v1/leads", params: { owner_id: "me" }
      expect(data).to be_empty
      get "/api/v1/leads", params: { owner_id: "invalido" }
      expect(data).to be_empty
      get "/api/v1/leads", params: { status: "open", q: lead.contact.name }
      expect(data.map { _1["id"] }).to eq([ lead.id ])
    end

    it "não atribui a quem não é membro ativo" do
      outsider = create(:user)
      contact = within_tenant(org) { create(:contact) }
      post "/api/v1/leads", params: { contact_id: contact.id, owner_id: outsider.id }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json.dig("error", "details", "owner")).to be_present
    end

    it "exclui lead com registro na auditoria" do
      lead = within_tenant(org) { create(:lead, owner: sdr) }
      delete "/api/v1/leads/#{lead.id}"
      expect(response).to have_http_status(:no_content)
      log = within_tenant(org) { AuditLog.find_by!(action: "lead.deleted") }
      expect(log.changeset["name"]).to eq(lead.display_name)
    end
  end

  it "executivo de contas vê só os leads de que é responsável e não cria" do
    ae = create(:user)
    add_member(org, user: ae, role: "account_executive")
    within_tenant(org) { create(:lead, owner: ae) && create(:lead, owner: sdr) }
    sign_in_to(org, ae)

    get "/api/v1/leads"
    expect(data.size).to eq(1)
    post "/api/v1/leads", params: { company: { name: "X" } }, as: :json
    expect(response).to have_http_status(:forbidden)
  end
end
