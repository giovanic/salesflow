require "rails_helper"

RSpec.describe "Solicitações de titulares (LGPD)", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdr) { create(:user) }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
  end

  def make_request(**attrs) = within_tenant(org) { create(:privacy_request, **attrs) }

  context "com privacy.manage" do
    before { sign_in_to(org, owner) }

    it "registra a solicitação com prazo de 15 dias e audita sem dados do titular" do
      post "/api/v1/privacy_requests", params: { kind: "deletion", subject_name: "Ana Titular",
        subject_email: "ana@exemplo.com.br", received_at: "2026-12-10T12:00:00Z", received_via: "email",
        notes: "Pediu por e-mail" }, as: :json

      expect(response).to have_http_status(:created)
      expect(data).to include("kind" => "deletion", "status" => "open", "due_on" => "2026-12-25",
        "identity_verified_at" => nil, "identity_verified_by" => nil, "contact_ids" => [], "report_available" => false)
      log = within_tenant(org) { AuditLog.find_by!(action: "privacy_request.created") }
      expect(log.metadata).to include("kind" => "deletion")
      expect(log.to_json).not_to include("ana@exemplo.com.br", "Ana Titular")
    end

    it "lista por prazo, filtra por tipo e vencidas" do
      late = make_request(received_at: 20.days.ago, kind: "access")
      fresh = make_request(kind: "deletion")
      done = make_request(received_at: 30.days.ago, status: "completed")

      get "/api/v1/privacy_requests"
      expect(data.pluck("id")).to eq([ done.id, late.id, fresh.id ])

      get "/api/v1/privacy_requests", params: { overdue: 1 }
      expect(data.pluck("id")).to eq([ late.id ])
      expect(data.first["overdue"]).to be(true)

      get "/api/v1/privacy_requests", params: { kind: "deletion", status: "open" }
      expect(data.pluck("id")).to eq([ fresh.id ])
      expect(json["meta"]["pagination"]).to include("total" => 1)
    end

    it "mostra uma solicitação" do
      request = make_request
      get "/api/v1/privacy_requests/#{request.id}"
      expect(response).to have_http_status(:ok)
      expect(data).to include("id" => request.id, "overdue" => false)
    end

    it "edita notas e resposta enquanto pendente" do
      request = make_request
      put "/api/v1/privacy_requests/#{request.id}", params: { notes: "Localizado", response: "Atendido" }, as: :json
      expect(response).to have_http_status(:ok)
      expect(data).to include("notes" => "Localizado", "response" => "Atendido", "status" => "open")
    end

    it "não edita solicitação concluída", openapi: false do
      request = make_request(status: "completed", completed_at: Time.current)
      put "/api/v1/privacy_requests/#{request.id}", params: { notes: "x" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "confirma a identidade uma vez só (idempotente) e audita" do
      request = make_request
      post "/api/v1/privacy_requests/#{request.id}/verify_identity"
      expect(response).to have_http_status(:ok)
      first_at = data["identity_verified_at"]
      expect(data["identity_verified_by"]).to include("id" => owner.id)
      expect(data["status"]).to eq("in_progress")

      post "/api/v1/privacy_requests/#{request.id}/verify_identity"
      expect(data["identity_verified_at"]).to eq(first_at)
      expect(within_tenant(org) { AuditLog.where(action: "privacy_request.identity_verified").count }).to eq(1)
    end

    it "conclui com a resposta depois de confirmada a identidade" do
      request = make_request
      post "/api/v1/privacy_requests/#{request.id}/verify_identity"
      post "/api/v1/privacy_requests/#{request.id}/complete", params: { response: "Dados enviados por e-mail" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(data).to include("status" => "completed", "response" => "Dados enviados por e-mail")
      expect(data["completed_by"]).to include("id" => owner.id)
      expect(data["completed_at"]).to be_present
      log = within_tenant(org) { AuditLog.find_by!(action: "privacy_request.completed") }
      expect(log.metadata).to eq("kind" => "access")
    end

    it "não conclui sem identidade confirmada", openapi: false do
      request = make_request
      post "/api/v1/privacy_requests/#{request.id}/complete", params: { response: "x" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("identity_required")
    end

    it "rejeita com motivo e audita" do
      request = make_request
      post "/api/v1/privacy_requests/#{request.id}/reject", params: { rejection_reason: "Identidade não confirmada" },
        as: :json
      expect(response).to have_http_status(:ok)
      expect(data).to include("status" => "rejected", "rejection_reason" => "Identidade não confirmada")
      expect(within_tenant(org) { AuditLog.where(action: "privacy_request.rejected").count }).to eq(1)
    end

    it "não rejeita sem motivo", openapi: false do
      request = make_request
      post "/api/v1/privacy_requests/#{request.id}/reject", params: { rejection_reason: " " }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "não conclui nem rejeita de novo uma solicitação encerrada", openapi: false do
      request = make_request(status: "rejected", rejection_reason: "x")
      post "/api/v1/privacy_requests/#{request.id}/reject", params: { rejection_reason: "y" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "mostra as pendentes no /me" do
      make_request
      make_request(status: "completed", completed_at: Time.current)
      get "/api/v1/me"
      expect(data.dig("current_organization", "privacy_requests_pending")).to eq(1)
    end
  end

  context "sem privacy.manage" do
    before { sign_in_to(org, sdr) }

    it "nega acesso", openapi: false do
      request = make_request
      get "/api/v1/privacy_requests"
      expect(response).to have_http_status(:forbidden)
      post "/api/v1/privacy_requests", params: { kind: "access", subject_name: "A", subject_email: "a@b.com" }, as: :json
      expect(response).to have_http_status(:forbidden)
      post "/api/v1/privacy_requests/#{request.id}/verify_identity"
      expect(response).to have_http_status(:forbidden)
    end

    it "não recebe o contador no /me", openapi: false do
      get "/api/v1/me"
      expect(data["current_organization"]).not_to have_key("privacy_requests_pending")
    end
  end

  it "não enxerga solicitação de outra organização", openapi: false do
    other_owner = create(:user)
    other = create_organization(owner: other_owner)
    foreign = within_tenant(other) { create(:privacy_request) }
    sign_in_to(org, owner)

    get "/api/v1/privacy_requests/#{foreign.id}"
    expect(response).to have_http_status(:not_found)
    post "/api/v1/privacy_requests/#{foreign.id}/verify_identity"
    expect(response).to have_http_status(:not_found)
    get "/api/v1/privacy_requests"
    expect(data).to be_empty
  end
end
