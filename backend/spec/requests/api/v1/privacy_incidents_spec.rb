require "rails_helper"

RSpec.describe "Incidentes de segurança (LGPD)", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:incident) { within_tenant(org) { create(:privacy_incident, risk_level: "relevant") } }

  context "com privacy.manage" do
    before { sign_in_to(org, owner) }

    it "registra o incidente com o prazo de comunicação" do
      post "/api/v1/privacy_incidents", params: { title: "Notebook furtado", detected_at: "2026-12-10T12:00:00Z",
        description: "Notebook de um SDR com exportação de leads", data_categories: %w[identification contact],
        affected_subjects: 120, risk_level: "relevant", containment: "Senha trocada e sessão encerrada" }, as: :json

      expect(response).to have_http_status(:created)
      expect(data).to include("status" => "open", "notification_due_on" => "2026-12-15", "notification_pending" => true,
        "data_categories" => %w[identification contact], "affected_subjects" => 120, "created_by" => include("id" => owner.id))
      expect(within_tenant(org) { AuditLog.where(action: "privacy_incident.created").count }).to eq(1)
    end

    it "lista, mostra e atualiza até encerrar, com auditoria" do
      incident
      get "/api/v1/privacy_incidents"
      expect(data.pluck("id")).to eq([ incident.id ])
      get "/api/v1/privacy_incidents/#{incident.id}"
      expect(data["title"]).to eq(incident.title)

      now = Time.current.iso8601
      put "/api/v1/privacy_incidents/#{incident.id}", params: { anpd_notified_at: now, subjects_notified_at: now }, as: :json
      expect(data["notification_pending"]).to be(false)
      put "/api/v1/privacy_incidents/#{incident.id}", params: { status: "closed" }, as: :json
      expect(data).to include("status" => "closed", "closed_at" => be_present)

      actions = within_tenant(org) { AuditLog.where("action LIKE 'privacy_incident%'").order(:created_at).pluck(:action) }
      expect(actions).to eq(%w[privacy_incident.updated privacy_incident.closed])
    end

    it "recusa registro sem descrição", openapi: false do
      post "/api/v1/privacy_incidents", params: { title: "X", detected_at: Time.current.iso8601 }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "não enxerga incidente de outra organização", openapi: false do
      foreign = within_tenant(create_organization) { create(:privacy_incident) }
      get "/api/v1/privacy_incidents/#{foreign.id}"
      expect(response).to have_http_status(:not_found)
      put "/api/v1/privacy_incidents/#{foreign.id}", params: { status: "closed" }, as: :json
      expect(response).to have_http_status(:not_found)
    end
  end

  it "sem privacy.manage não vê nem registra", openapi: false do
    sdr = create(:user)
    add_member(org, user: sdr, role: "sdr")
    sign_in_to(org, sdr)
    get "/api/v1/privacy_incidents/#{incident.id}"
    expect(response).to have_http_status(:forbidden)
    post "/api/v1/privacy_incidents", params: { title: "X" }, as: :json
    expect(response).to have_http_status(:forbidden)
  end
end
