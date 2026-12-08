require "rails_helper"

RSpec.describe "Consumo do AI Copilot", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user) }
  let(:sdr) { create(:user, name: "Bruna Lima") }
  let(:other_sdr) { create(:user, name: "Carlos Dias") }
  let(:viewer) { create(:user) }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
    add_member(org, user: viewer, role: "viewer")
    enable_ai(org, monthly_credit_limit: 800)
    at = Time.zone.local(2026, 12, 5, 15)
    within_tenant(org) do
      create(:ai_request, user: sdr, created_at: at, cost_micros: 20_000, feedback: "useful")
      create(:ai_request, user: other_sdr, feature: "next_action", created_at: at, cost_micros: 50_000)
    end
  end

  it "o gestor vê o consumo da organização no mês, por recurso e por pessoa" do
    sign_in_to(org, manager)
    get "/api/v1/ai_usage", params: { month: "2026-12" }

    expect(response).to have_http_status(:ok)
    expect(data).to include("month" => "2026-12", "credits_used" => 7.0, "credit_limit" => 800)
    expect(data["by_user"].map { |row| row.dig("user", "name") }).to eq([ "Carlos Dias", "Bruna Lima" ])
    expect(data["by_feature"].map { |row| row["feature"] }).to contain_exactly("lead_summary", "next_action")
    expect(data["me"]).to include("daily_limit")
  end

  it "o SDR vê só o próprio consumo" do
    sign_in_to(org, sdr)
    get "/api/v1/ai_usage", params: { month: "2026-12" }

    expect(response).to have_http_status(:ok)
    expect(data["by_user"].map { |row| row.dig("user", "id") }).to eq([ sdr.id ])
    expect(data["by_feature"].map { |row| row["feature"] }).to eq([ "lead_summary" ])
    expect(data).to include("credits_used" => 2.0, "credit_limit" => nil)
  end

  it "mês inválido é 422", openapi: false do
    sign_in_to(org, manager)
    get "/api/v1/ai_usage", params: { month: "dezembro" }
    expect(response).to have_http_status(:unprocessable_content)
    expect(error_code).to eq("validation_failed")
  end

  it "sem ai.use nem organization.manage é 403", openapi: false do
    sign_in_to(org, viewer)
    get "/api/v1/ai_usage"
    expect(response).to have_http_status(:forbidden)
  end
end
