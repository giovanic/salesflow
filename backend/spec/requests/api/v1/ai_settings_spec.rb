require "rails_helper"

RSpec.describe "Configuração da IA", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:sdr) { create(:user) }
  let(:viewer) { create(:user) }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: viewer, role: "viewer")
  end

  context "com organization.manage" do
    before { sign_in_to(org, owner) }

    it "mostra a configuração" do
      get "/api/v1/ai_settings"

      expect(response).to have_http_status(:ok)
      expect(data).to include("enabled" => false, "monthly_credit_limit" => 3000, "monthly_credit_max" => 10_000,
        "user_daily_limit" => 100, "provider" => "sandbox")
    end

    it "não liga sem o aceite" do
      put "/api/v1/ai_settings", params: { enabled: true }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("terms_required")
    end

    it "liga com o aceite e o /me passa a dizer que a IA está ligada" do
      put "/api/v1/ai_settings", params: { enabled: true, accept_terms: true, monthly_credit_limit: 1500 }, as: :json

      expect(response).to have_http_status(:ok)
      expect(data).to include("enabled" => true, "monthly_credit_limit" => 1500)
      expect(data.dig("enabled_by", "id")).to eq(owner.id)

      get "/api/v1/me"
      expect(data.dig("current_organization", "ai_enabled")).to be(true)
    end

    it "recusa limite acima do teto", openapi: false do
      put "/api/v1/ai_settings", params: { monthly_credit_limit: 20_000 }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("validation_failed")
    end
  end

  it "SDR vê, mas não altera", openapi: false do
    sign_in_to(org, sdr)
    get "/api/v1/ai_settings"
    expect(response).to have_http_status(:ok)

    put "/api/v1/ai_settings", params: { enabled: true, accept_terms: true }, as: :json
    expect(response).to have_http_status(:forbidden)
  end

  it "quem não usa a IA nem configura a organização não vê", openapi: false do
    sign_in_to(org, viewer)
    get "/api/v1/ai_settings"
    expect(response).to have_http_status(:forbidden)
  end
end
