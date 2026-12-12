require "rails_helper"
require "sidekiq/api"

RSpec.describe "Saúde da plataforma", openapi: false do
  describe "GET /health/ready" do
    it "responde 503 quando o Redis não responde" do
      allow(Sidekiq).to receive(:redis).and_raise(RedisClient::CannotConnectError)
      get "/health/ready"
      expect(response).to have_http_status(:service_unavailable)
      expect(response.parsed_body).to eq("status" => "degraded", "checks" => { "database" => "ok", "redis" => "fail" })
    end
  end

  describe "GET /health/metrics" do
    def metrics(token) = get("/health/metrics", headers: { "Authorization" => "Bearer #{token}" })

    context "sem METRICS_TOKEN" do
      it "não existe" do
        metrics("qualquer")
        expect(response).to have_http_status(:not_found)
      end
    end

    context "com METRICS_TOKEN" do
      around do |example|
        ENV["METRICS_TOKEN"] = "segredo"
        example.run
      ensure
        ENV.delete("METRICS_TOKEN")
      end

      before do
        allow(Sidekiq::Stats).to receive(:new).and_return(double(processes_size: 1, retry_size: 0, dead_size: 2))
        allow(Sidekiq::Queue).to receive(:all).and_return([ double(name: "default", size: 1, latency: 3.2) ])
        allow(Sidekiq::Cron::Job).to receive(:find).and_return(double(last_enqueue_time: 30.seconds.ago))
        allow(RowLevelSecurity).to receive(:active?).and_return(true)
      end

      it "recusa token errado" do
        metrics("errado")
        expect(response).to have_http_status(:unauthorized)
      end

      it "devolve os números e 200 quando está tudo em dia" do
        metrics("segredo")
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("alerts" => [], "late_messages" => 0, "late_webhooks" => 0,
          "queues" => { "default" => { "size" => 1, "latency_seconds" => 3 } })
        expect(response.parsed_body["sidekiq"]).to include("processes" => 1, "dead" => 2)
      end

      it "responde 503 com o motivo quando o Sidekiq parou ou há evento atrasado" do
        allow(Sidekiq::Stats).to receive(:new).and_return(double(processes_size: 0, retry_size: 0, dead_size: 0))
        organization = create_organization
        within_tenant(organization) do
          WebhookEvent.create!(channel_account: create(:channel_account, :whatsapp), provider: "whatsapp_cloud", external_id: "e1",
            event_type: "message", payload: {}, status: "pending", received_at: 20.minutes.ago)
        end
        metrics("segredo")
        expect(response).to have_http_status(:service_unavailable)
        expect(response.parsed_body["alerts"]).to contain_exactly("sidekiq_down", "webhooks_late")
      end

      it "não acusa atraso de organização suspensa: os jobs dela não rodam" do
        organization = create_organization
        within_tenant(organization) do
          account = create(:channel_account, :whatsapp)
          WebhookEvent.create!(channel_account: account, provider: "whatsapp_cloud", external_id: "e1",
            event_type: "message", payload: {}, status: "pending", received_at: 20.minutes.ago)
          contact = create(:contact)
          Conversation.create!(contact: contact, channel: "whatsapp", channel_account: account).messages.create!(contact: contact,
            channel: "whatsapp", channel_account: account, direction: "outbound", status: "queued", body: "Oi",
            to_address: "+5511999990000", idempotency_key: "k1", created_at: 1.hour.ago)
        end
        metrics("segredo")
        expect(response.parsed_body["alerts"]).to contain_exactly("messages_late", "webhooks_late")
        organization.update!(status: "suspended")
        metrics("segredo")
        expect(response.parsed_body["alerts"]).to eq([])
      end
    end
  end
end
