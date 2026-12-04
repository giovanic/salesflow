require "rails_helper"

RSpec.describe "Atividades", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:sdr) { create(:user) }
  let(:other_sdr) { create(:user) }
  let!(:contact) { within_tenant(org) { create(:contact, company: create(:company)) } }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
  end

  it "registra ligação no lead, que aparece também no contato e na empresa e atualiza a última atividade" do
    lead = within_tenant(org) { create(:lead, contact: contact, owner: sdr) }
    sign_in_to(org, sdr)

    post "/api/v1/activities", params: {
      lead_id: lead.id, kind: "call", subject: "Primeira ligação", outcome: "Atendeu", body: "Pediu proposta"
    }, as: :json
    expect(response).to have_http_status(:created)
    expect(data).to include("contact_id" => contact.id, "company_id" => contact.company_id, "mine" => true)

    get "/api/v1/activities", params: { contact_id: contact.id }
    expect(data.map { _1["subject"] }).to eq([ "Primeira ligação" ])
    get "/api/v1/activities", params: { company_id: contact.company_id }
    expect(data.size).to eq(1)
    expect(within_tenant(org) { lead.reload.last_activity_at }).to be_present
  end

  it "esconde atividades de leads que a pessoa não vê, mesmo na linha do tempo do contato" do
    lead = within_tenant(org) { create(:lead, contact: contact, owner: other_sdr) }
    within_tenant(org) do
      create(:activity, lead: lead, user: other_sdr, subject: "Do outro SDR")
      create(:activity, contact: contact, user: other_sdr, subject: "Do contato")
    end
    sign_in_to(org, sdr)

    get "/api/v1/activities", params: { contact_id: contact.id }
    expect(data.map { _1["subject"] }).to eq([ "Do contato" ])

    get "/api/v1/activities", params: { lead_id: lead.id }
    expect(response).to have_http_status(:not_found)
  end

  it "tarefa exige prazo, pode ser concluída e só o autor edita ou exclui" do
    sign_in_to(org, sdr)
    post "/api/v1/activities", params: { contact_id: contact.id, kind: "task", subject: "Retornar" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)

    post "/api/v1/activities",
      params: { contact_id: contact.id, kind: "task", subject: "Retornar", due_at: 1.day.from_now.iso8601 }, as: :json
    task_id = data["id"]
    get "/api/v1/activities", params: { contact_id: contact.id, open_tasks: "true" }
    expect(data.size).to eq(1)

    patch "/api/v1/activities/#{task_id}", params: { completed: true }, as: :json
    expect(data["completed_at"]).to be_present

    sign_in_to(org, other_sdr)
    patch "/api/v1/activities/#{task_id}", params: { subject: "Alterado" }, as: :json
    expect(response).to have_http_status(:forbidden)
    delete "/api/v1/activities/#{task_id}"
    expect(response).to have_http_status(:forbidden)
  end

  it "lista as minhas tarefas abertas, da que vence antes para a que vence depois" do
    lead = within_tenant(org) { create(:lead, contact: contact, owner: sdr) }
    within_tenant(org) do
      create(:activity, lead: lead, user: sdr, kind: "task", subject: "Depois", due_at: 2.days.from_now)
      create(:activity, lead: lead, user: sdr, kind: "task", subject: "Atrasada", due_at: 1.day.ago)
      create(:activity, lead: lead, user: sdr, kind: "task", subject: "Feita", due_at: 1.hour.from_now, completed_at: Time.current)
      create(:activity, lead: lead, user: sdr, kind: "call", subject: "Ligação")
      create(:activity, contact: contact, user: other_sdr, kind: "task", subject: "Do outro", due_at: 1.hour.from_now)
    end
    sign_in_to(org, sdr)

    get "/api/v1/activities", params: { mine: "true" }
    expect(response).to have_http_status(:ok)
    expect(data.map { _1["subject"] }).to eq(%w[Atrasada Depois])
  end

  it "exige o registro alvo e permissão para editá-lo" do
    viewer = create(:user)
    add_member(org, user: viewer, role: "viewer")
    sign_in_to(org, viewer)

    get "/api/v1/activities"
    expect(response).to have_http_status(:bad_request)
    post "/api/v1/activities", params: { contact_id: contact.id, kind: "note", subject: "x" }, as: :json
    expect(response).to have_http_status(:forbidden)
  end
end
