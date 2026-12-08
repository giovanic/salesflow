require "rails_helper"

RSpec.describe "Consentimento por canal", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:sdr) { create(:user) }
  let(:viewer) { create(:user) }
  let(:contact) { within_tenant(org) { create(:contact, phone: "(11) 98888-7777") } }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: viewer, role: "viewer")
  end

  context "como SDR (contacts.manage)" do
    before { sign_in_to(org, sdr) }

    it "registra o consentimento de WhatsApp com a origem e grava no histórico" do
      put "/api/v1/contacts/#{contact.id}/consents/whatsapp", params: { status: "opted_in", source: "Formulário do site" },
        as: :json

      expect(response).to have_http_status(:ok)
      expect(data).to include("channel" => "whatsapp", "status" => "opted_in", "source" => "Formulário do site")
      event = within_tenant(org) { contact.history_events.find_by!(action: "consent_changed") }
      expect(event.changeset).to eq("whatsapp" => [ nil, "opted_in" ])
    end

    it "mostra consentimentos e bloqueios na ficha do contato" do
      within_tenant(org) { Privacy::Suppress.call(channel: "phone", address: contact.phone, reason: "unsubscribed") }

      get "/api/v1/contacts/#{contact.id}"

      expect(data["consents"]).to include("phone" => include("status" => "opted_out"), "email" => nil)
      expect(data["suppressed"]).to eq("email" => false, "whatsapp" => false, "phone" => true)
    end

    it "exige a origem", openapi: false do
      put "/api/v1/contacts/#{contact.id}/consents/email", params: { status: "opted_in" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "recusa canal desconhecido", openapi: false do
      put "/api/v1/contacts/#{contact.id}/consents/sms", params: { status: "opted_in", source: "x" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "leitor não altera", openapi: false do
    sign_in_to(org, viewer)
    put "/api/v1/contacts/#{contact.id}/consents/email", params: { status: "opted_in", source: "x" }, as: :json
    expect(response).to have_http_status(:forbidden)
  end
end
