require "rails_helper"

RSpec.describe "Pedidos ao AI Copilot", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:sdr) { create(:user) }
  let(:other_sdr) { create(:user) }
  let(:viewer) { create(:user) }
  let(:lead) { within_tenant(org) { create(:lead, owner: sdr, contact: create(:contact, name: "Ana Souza")) } }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
    add_member(org, user: viewer, role: "viewer")
    enable_ai(org)
  end

  def ask(feature: "lead_summary", **extra)
    post "/api/v1/ai_requests", params: { feature: feature, lead_id: lead.id, **extra }, as: :json
  end

  context "como SDR dono do lead" do
    before { sign_in_to(org, sdr) }

    it "pede o resumo, o job processa e o resultado aparece" do
      ask

      expect(response).to have_http_status(:accepted)
      expect(data).to include("feature" => "lead_summary", "status" => "pending", "lead_id" => lead.id, "reused" => false)

      perform_enqueued_jobs
      get "/api/v1/ai_requests/#{data['id']}"

      expect(response).to have_http_status(:ok)
      expect(data["status"]).to eq("succeeded")
      expect(data.dig("result", "resumo")).to include("Ana Souza")
    end

    it "devolve o mesmo resultado sem custo quando nada mudou" do
      ask
      perform_enqueued_jobs
      ask

      expect(response).to have_http_status(:ok)
      expect(data).to include("reused" => true, "status" => "succeeded", "credits" => 0.0)
    end

    it "lista o último pedido de cada recurso do lead" do
      ask
      perform_enqueued_jobs

      get "/api/v1/ai_requests", params: { lead_id: lead.id, latest: 1 }

      expect(response).to have_http_status(:ok)
      expect(data.map { |row| row["feature"] }).to eq([ "lead_summary" ])
    end

    it "registra o feedback e o uso da sugestão" do
      ask
      id = data["id"]
      perform_enqueued_jobs

      post "/api/v1/ai_requests/#{id}/feedback", params: { rating: "not_useful", comment: "Faltou o orçamento" }, as: :json
      expect(response).to have_http_status(:ok)
      expect(data).to include("feedback" => "not_useful", "feedback_comment" => "Faltou o orçamento")

      post "/api/v1/ai_requests/#{id}/applied", params: { applied_action: "copy" }, as: :json
      expect(response).to have_http_status(:ok)
      expect(data["applied_at"]).to be_present
    end

    it "avaliação desconhecida é recusada", openapi: false do
      ask
      post "/api/v1/ai_requests/#{data['id']}/feedback", params: { rating: "talvez" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "limita a 10 pedidos por minuto", openapi: false do
      11.times { ask(force: true) }
      expect(response).to have_http_status(:too_many_requests)
    end

    it "IA desligada responde ai_disabled", openapi: false do
      org.update!(settings: {})
      ask
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("ai_disabled")
    end
  end

  context "outros recursos" do
    include CadenceHelpers

    let(:executive) { create(:user) }
    let(:manager) { create(:user) }

    before do
      add_member(org, user: executive, role: "account_executive")
      add_member(org, user: manager, role: "sales_manager")
    end

    it "sugere resposta para uma conversa" do
      conversation = ai_inbound(org, lead, body: "Pode me mandar a proposta?").conversation
      sign_in_to(org, sdr)

      post "/api/v1/ai_requests", params: { feature: "reply_draft", conversation_id: conversation.id,
        params: { tom: "formal", instrucao: "Confirme o envio até sexta" } }, as: :json

      expect(response).to have_http_status(:accepted)
      expect(data).to include("feature" => "reply_draft", "conversation_id" => conversation.id,
        "params" => { "tom" => "formal", "instrucao" => "Confirme o envio até sexta" })
    end

    it "prepara a reunião para o executivo" do
      meeting = within_tenant(org) { create(:meeting, lead: lead, booked_by: sdr, assigned_to: executive) }
      sign_in_to(org, executive)

      post "/api/v1/ai_requests", params: { feature: "meeting_prep", meeting_id: meeting.id }, as: :json

      expect(response).to have_http_status(:accepted)
      perform_enqueued_jobs
      get "/api/v1/ai_requests/#{data['id']}"
      expect(data["status"]).to eq("succeeded")
      expect(data.dig("result", "perguntas")).to be_present
    end

    it "escreve o e-mail de um passo de cadência" do
      cadence = build_cadence(org, steps: [ email_step ])
      sign_in_to(org, manager)

      post "/api/v1/ai_requests", params: { feature: "cadence_step_draft", cadence_id: cadence.id, params: { posicao: 2 } },
        as: :json

      expect(response).to have_http_status(:accepted)
      expect(data["cadence_id"]).to eq(cadence.id)
    end

    it "WhatsApp fora da janela responde whatsapp_window_closed", openapi: false do
      whatsapp = within_tenant(org) do
        account = create(:channel_account, channel: "whatsapp", settings: { "phone_number_id" => "1" })
        lead.contact.update!(phone: "(11) 98888-7777")
        Messaging::RecordInbound.call(account: account, channel: "whatsapp", from_address: "5511988887777", body: "Oi",
          external_id: "wamid.9", received_at: 2.days.ago).conversation
      end
      sign_in_to(org, sdr)

      post "/api/v1/ai_requests", params: { feature: "reply_draft", conversation_id: whatsapp.id }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("whatsapp_window_closed")
    end
  end

  context "insights da operação" do
    let(:manager) { create(:user, name: "Gestora Zélia") }

    before do
      add_member(org, user: manager, role: "sales_manager")
      within_tenant(org) { TeamMembership.create!(team: create(:team, name: "Inbound"), user: sdr) }
    end

    def ask_insights(**params)
      post "/api/v1/ai_requests", params: { feature: "team_insights", params: params }, as: :json
    end

    it "gera os insights e devolve os nomes reais no lugar de P1, P2…" do
      sign_in_to(org, manager)
      ask_insights(from: Date.current.beginning_of_month.iso8601, to: Date.current.iso8601)

      expect(response).to have_http_status(:accepted)
      expect(data).to include("feature" => "team_insights", "lead_id" => nil)
      expect(data["params"]).not_to have_key("pessoas")

      perform_enqueued_jobs
      get "/api/v1/ai_requests/#{data['id']}"

      expect(data["status"]).to eq("succeeded")
      expect(data.dig("result", "atencao", 0, "texto")).to start_with(sdr.name)
      expect(data["result"].to_json).not_to include("P1")
    end

    it "período inválido é 422", openapi: false do
      sign_in_to(org, manager)
      ask_insights(from: "2026-12-10", to: "2026-12-01")
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("validation_failed")
      expect(json.dig("error", "message")).to start_with("Período inválido")
    end

    it "gestor sem ai.insights é 403", openapi: false do
      reader = create(:user)
      within_tenant(org) do
        role = Role.create!(name: "Gestor sem insights", permissions: %w[analytics.read analytics.read_team ai.use])
        add_member(org, user: reader, role: role.key)
      end
      sign_in_to(org, reader)
      ask_insights
      expect(response).to have_http_status(:forbidden)
    end

    it "SDR é 403", openapi: false do
      sign_in_to(org, sdr)
      ask_insights
      expect(response).to have_http_status(:forbidden)
    end
  end

  it "lead de outro SDR é 404", openapi: false do
    sign_in_to(org, other_sdr)
    ask
    expect(response).to have_http_status(:not_found)
  end

  it "sem ai.use é 403", openapi: false do
    sign_in_to(org, viewer)
    ask
    expect(response).to have_http_status(:forbidden)
  end

  it "o pedido de outra pessoa é 404", openapi: false do
    sign_in_to(org, sdr)
    ask
    id = data["id"]

    sign_in_to(org, owner)
    get "/api/v1/ai_requests/#{id}"
    expect(response).to have_http_status(:not_found)
  end
end
