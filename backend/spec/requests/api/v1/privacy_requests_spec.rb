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

      get "/api/v1/privacy_requests", params: { status: "pending" }
      expect(data.pluck("id")).to eq([ late.id, fresh.id ])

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

    describe "localizar e anonimizar" do
      let!(:contact) { within_tenant(org) { create(:contact, name: "Ana Titular", email: "ana@exemplo.com.br", phone: "11988887777") } }
      let(:request_id) { make_request(kind: "deletion", subject_email: "ana@exemplo.com.br", subject_phone: "(11) 98888-7777").id }

      it "lista os contatos que podem ser o titular" do
        within_tenant(org) { Suppression.create!(channel: "email", address: "ana@exemplo.com.br", reason: "manual") }
        get "/api/v1/privacy_requests/#{request_id}/matches"

        expect(response).to have_http_status(:ok)
        expect(data["suppressions_count"]).to eq(1)
        expect(data["contacts"].sole).to include("id" => contact.id, "name" => "Ana Titular",
          "matched_by" => %w[email phone], "leads_count" => 0, "conversations_count" => 0)
      end

      it "grava os contatos marcados e põe a solicitação em andamento" do
        put "/api/v1/privacy_requests/#{request_id}/contacts", params: { contact_ids: [ contact.id ] }, as: :json
        expect(response).to have_http_status(:ok)
        expect(data).to include("contact_ids" => [ contact.id ], "status" => "in_progress",
          "contacts" => [ { "id" => contact.id, "name" => "Ana Titular", "anonymized" => false } ])
      end

      it "recusa contato de outra organização", openapi: false do
        foreign = within_tenant(create_organization) { create(:contact) }
        put "/api/v1/privacy_requests/#{request_id}/contacts", params: { contact_ids: [ foreign.id ] }, as: :json
        expect(response).to have_http_status(:unprocessable_content)
        expect(error_code).to eq("invalid_contacts")
      end

      it "anonimiza com a identidade conferida e o nome digitado, e audita só as contagens" do
        post "/api/v1/privacy_requests/#{request_id}/verify_identity"
        put "/api/v1/privacy_requests/#{request_id}/contacts", params: { contact_ids: [ contact.id ] }, as: :json
        post "/api/v1/privacy_requests/#{request_id}/anonymize", params: { confirmation: "ana titular" }, as: :json

        expect(response).to have_http_status(:ok)
        expect(data).to include("contacts" => 1, "leads" => 0, "suppressions" => 3)
        log = within_tenant(org) { AuditLog.find_by!(action: "privacy_request.subject_anonymized") }
        expect(log.metadata["counts"]).to include("contacts" => 1)
        expect(log.to_json).not_to include("ana@exemplo.com.br", "Ana Titular")

        get "/api/v1/contacts/#{contact.id}"
        expect(data).to include("anonymized_at" => be_present, "name" => start_with("Titular removido"))
        put "/api/v1/contacts/#{contact.id}", params: { name: "Ana de novo" }, as: :json
        expect(response).to have_http_status(:forbidden)
      end

      it "exige identidade, contatos, nome certo e o tipo exclusão", openapi: false do
        url = "/api/v1/privacy_requests/#{request_id}"
        post "#{url}/anonymize", params: { confirmation: "Ana Titular" }, as: :json
        expect(error_code).to eq("identity_required")
        post "#{url}/verify_identity"
        post "#{url}/anonymize", params: { confirmation: "Ana Titular" }, as: :json
        expect(error_code).to eq("contacts_required")
        put "#{url}/contacts", params: { contact_ids: [ contact.id ] }, as: :json
        post "#{url}/anonymize", params: { confirmation: "Outra" }, as: :json
        expect(error_code).to eq("confirmation_mismatch")

        access = make_request(kind: "access", identity_verified_at: Time.current, contact_ids: [ contact.id ])
        post "/api/v1/privacy_requests/#{access.id}/anonymize", params: { confirmation: "Ana Titular" }, as: :json
        expect(error_code).to eq("invalid_kind")
        expect(within_tenant(org) { contact.reload }).not_to be_anonymized
      end
    end

    describe "relatório de acesso" do
      let(:contact) { within_tenant(org) { create(:contact, name: "Ana Titular") } }
      let(:request_id) { make_request(identity_verified_at: Time.current, contact_ids: [ contact.id ]).id }

      it "gera em segundo plano" do
        perform_enqueued_jobs { post "/api/v1/privacy_requests/#{request_id}/report" }
        expect(response).to have_http_status(:accepted)

        get "/api/v1/privacy_requests/#{request_id}"
        expect(data["report_available"]).to be(true)
        expect(Time.zone.parse(data["report_expires_at"])).to be_within(1.minute).of(7.days.from_now)
      end

      it "baixa em HTML e JSON, com auditoria", openapi: false do
        perform_enqueued_jobs { post "/api/v1/privacy_requests/#{request_id}/report" }

        get "/api/v1/privacy_requests/#{request_id}/report_download"
        expect(response.headers["Content-Disposition"]).to include("attachment", ".html")
        expect(response.body).to include("Ana Titular")
        get "/api/v1/privacy_requests/#{request_id}/report_download", params: { file: "json" }
        expect(JSON.parse(response.body)["contatos"].sole["nome"]).to eq("Ana Titular")
        actions = within_tenant(org) { AuditLog.where("action LIKE 'privacy_request.report%'").order(:created_at).pluck(:action, :actor_id) }
        expect(actions).to eq([ [ "privacy_request.report_generated", owner.id ], [ "privacy_request.report_downloaded", owner.id ],
          [ "privacy_request.report_downloaded", owner.id ] ])
      end

      it "expira em 7 dias e não existe para quem não gere a privacidade", openapi: false do
        get "/api/v1/privacy_requests/#{request_id}/report_download"
        expect(response).to have_http_status(:gone)
        perform_enqueued_jobs { post "/api/v1/privacy_requests/#{request_id}/report" }
        travel(8.days) { get "/api/v1/privacy_requests/#{request_id}/report_download" }
        expect(response).to have_http_status(:gone)

        sign_in_to(org, sdr)
        get "/api/v1/privacy_requests/#{request_id}/report_download"
        expect(response).to have_http_status(:forbidden)
      end

      it "só para acesso ou informação, com identidade conferida", openapi: false do
        post "/api/v1/privacy_requests/#{make_request(contact_ids: [ contact.id ]).id}/report"
        expect(error_code).to eq("identity_required")
        post "/api/v1/privacy_requests/#{make_request(kind: 'deletion', identity_verified_at: Time.current).id}/report"
        expect(error_code).to eq("invalid_kind")
      end
    end

    it "oposição bloqueia os três canais e para a cadência" do
      enrollment = within_tenant(org) do
        contact = create(:contact, email: "ana@exemplo.com.br", phone: "11988887777")
        cadence = Cadence.create!(name: "C", status: "active")
        campaign = Campaign.create!(name: "P", cadence: cadence, status: "running")
        campaign.enrollments.create!(cadence: cadence, lead: create(:lead, contact: contact), contact: contact)
      end
      request = make_request(kind: "opposition", identity_verified_at: Time.current, contact_ids: [ enrollment.contact_id ],
        subject_email: "outro@exemplo.com.br")

      post "/api/v1/privacy_requests/#{request.id}/suppress"

      expect(response).to have_http_status(:ok)
      expect(data).to eq("suppressed" => 4)
      within_tenant(org) do
        expect(Suppression.order(:channel, :address).pluck(:channel, :address)).to eq([ [ "email", "ana@exemplo.com.br" ],
          [ "email", "outro@exemplo.com.br" ], [ "phone", "+5511988887777" ], [ "whatsapp", "+5511988887777" ] ])
        expect(enrollment.reload).to have_attributes(status: "stopped", stop_reason: "opted_out")
        expect(AuditLog.find_by!(action: "privacy_request.subject_suppressed").metadata).to eq("kind" => "opposition", "count" => 4)
      end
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
