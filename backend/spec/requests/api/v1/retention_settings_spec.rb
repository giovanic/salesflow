require "rails_helper"

RSpec.describe "Retenção de dados (LGPD)", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let!(:idle) do
    within_tenant(org) { create(:contact).tap { |contact| contact.update_columns(updated_at: 20.months.ago, created_at: 20.months.ago) } }
  end

  context "com privacy.manage" do
    before { sign_in_to(org, owner) }

    it "mostra os prazos, os fixos e a prévia" do
      get "/api/v1/retention_settings"

      expect(response).to have_http_status(:ok)
      expect(data).to include("ai_results_days" => 90, "message_bodies_months" => nil, "inactive_contacts_months" => nil)
      expect(data["fixed"].first).to include("key" => "webhook_payloads", "label" => be_present, "period" => "30 dias")
      expect(data["preview"]).to include("inactive_contacts" => 0)
    end

    it "mostra a prévia de um valor ainda não salvo, sem gravar", openapi: false do
      get "/api/v1/retention_settings", params: { inactive_contacts_months: 12 }
      expect(data).to include("inactive_contacts_months" => 12, "preview" => include("inactive_contacts" => 1))
      get "/api/v1/retention_settings", params: { inactive_contacts_months: 24 }
      expect(data["preview"]["inactive_contacts"]).to eq(0)
      get "/api/v1/retention_settings"
      expect(data["inactive_contacts_months"]).to be_nil
    end

    it "liga a anonimização automática com o aviso confirmado e audita" do
      put "/api/v1/retention_settings", params: { inactive_contacts_months: 12, message_bodies_months: 6, accept: true }, as: :json

      expect(response).to have_http_status(:ok)
      expect(data).to include("inactive_contacts_months" => 12, "message_bodies_months" => 6, "ai_results_days" => 90)
      log = within_tenant(org) { AuditLog.find_by!(action: "privacy.retention_changed") }
      expect(log.changeset).to include("inactive_contacts_months" => [ nil, 12 ])
      expect(within_tenant(org) { idle.reload }).not_to be_anonymized
    end

    it "não liga nem encurta sem confirmar; desligar não pede", openapi: false do
      put "/api/v1/retention_settings", params: { inactive_contacts_months: 24 }, as: :json
      expect(error_code).to eq("confirmation_required")
      put "/api/v1/retention_settings", params: { inactive_contacts_months: 24, accept: true }, as: :json
      expect(response).to have_http_status(:ok)
      put "/api/v1/retention_settings", params: { inactive_contacts_months: 12 }, as: :json
      expect(error_code).to eq("confirmation_required")
      put "/api/v1/retention_settings", params: { inactive_contacts_months: nil }, as: :json
      expect(data["inactive_contacts_months"]).to be_nil
    end

    it "recusa valor fora da faixa", openapi: false do
      [ { ai_results_days: 10 }, { ai_results_days: nil }, { message_bodies_months: 3 }, { inactive_contacts_months: 6, accept: true } ].each do |attrs|
        put "/api/v1/retention_settings", params: attrs, as: :json
        expect(error_code).to eq("validation_failed")
      end
    end
  end

  it "sem privacy.manage não vê nem altera", openapi: false do
    sdr = create(:user)
    add_member(org, user: sdr, role: "sdr")
    sign_in_to(org, sdr)
    get "/api/v1/retention_settings"
    expect(response).to have_http_status(:forbidden)
    put "/api/v1/retention_settings", params: { ai_results_days: 60 }, as: :json
    expect(response).to have_http_status(:forbidden)
  end
end
