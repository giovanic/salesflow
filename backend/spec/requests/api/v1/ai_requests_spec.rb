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
