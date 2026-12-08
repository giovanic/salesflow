require "rails_helper"

RSpec.describe "Webhook do WhatsApp", type: :request do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, :whatsapp, default: true) } }
  let(:contact) { within_tenant(org) { create(:contact, phone: "(11) 98888-7777") } }
  let!(:lead) { within_tenant(org) { create(:lead, contact: contact) } }

  def deliver_webhook(payload, token: account.webhook_token, signature: nil)
    body = JSON.generate(payload)
    post "/webhooks/whatsapp/#{token}", params: body,
      headers: { "CONTENT_TYPE" => "application/json", "X-Hub-Signature-256" => signature || whatsapp_signature(body) }
  end

  describe "verificação (GET)" do
    it "devolve o desafio com o token de verificação certo" do
      get "/webhooks/whatsapp/#{account.webhook_token}",
        params: { "hub.mode" => "subscribe", "hub.verify_token" => account.verify_token, "hub.challenge" => "12345" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to eq("12345")
    end

    it "recusa token de verificação errado", openapi: false do
      get "/webhooks/whatsapp/#{account.webhook_token}",
        params: { "hub.mode" => "subscribe", "hub.verify_token" => "errado", "hub.challenge" => "12345" }
      expect(response).to have_http_status(:forbidden)
    end
  end

  it "recusa assinatura inválida sem gravar nada", openapi: false do
    deliver_webhook(whatsapp_payload(messages: [ whatsapp_text("wamid.1", "Oi") ]), signature: "sha256=00")
    expect(response).to have_http_status(:unauthorized)
    expect(within_tenant(org) { WebhookEvent.count }).to eq(0)
  end

  it "responde 404 para token desconhecido", openapi: false do
    deliver_webhook(whatsapp_payload, token: "nao-existe")
    expect(response).to have_http_status(:not_found)
  end

  it "o mesmo webhook duas vezes grava cada evento uma vez (teste crítico 5)" do
    payload = whatsapp_payload(messages: [ whatsapp_text("wamid.in1", "Tenho interesse") ])

    perform_enqueued_jobs do
      deliver_webhook(payload)
      deliver_webhook(payload)
    end

    expect(response).to have_http_status(:ok)
    within_tenant(org) do
      expect(WebhookEvent.count).to eq(1)
      expect(WebhookEvent.last.status).to eq("processed")
      expect(Message.inbound.count).to eq(1)
      expect(Message.inbound.last).to have_attributes(body: "Tenho interesse", contact_id: contact.id)
    end
  end

  it "ignora eventos de outro número do mesmo app da Meta (phone_number_id diferente do da conta)", openapi: false do
    payload = whatsapp_payload(messages: [ whatsapp_text("wamid.outro", "Oi") ], phone_number_id: "5550001")

    perform_enqueued_jobs { deliver_webhook(payload) }

    expect(response).to have_http_status(:ok)
    within_tenant(org) do
      expect(WebhookEvent.count).to eq(0)
      expect(Message.count).to eq(0)
    end
  end

  it "não deixa o token de uma organização gravar dados em outra", openapi: false do
    other_org = create_organization
    other_account = within_tenant(other_org) { create(:channel_account, :whatsapp, default: true) }

    perform_enqueued_jobs do
      deliver_webhook(whatsapp_payload(messages: [ whatsapp_text("wamid.x", "Oi") ]), token: other_account.webhook_token)
    end

    expect(within_tenant(org) { Message.count }).to eq(0)
    expect(within_tenant(other_org) { WebhookEvent.count }).to eq(1)
  end
end
