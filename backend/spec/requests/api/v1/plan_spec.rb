require "rails_helper"

RSpec.describe "Plano e limites", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  # Limites pequenos para os exemplos, no lugar dos do Starter.
  def small_plan(**limits)
    stub_const("Plan::CATALOG", Plan::CATALOG.merge("starter" => Plan.fetch("starter").with(**limits)))
    org.update!(plan: "starter")
  end

  def invite(email) = post("/api/v1/invitations", params: { email: email, role_id: role_in(org, "sdr").id }, as: :json)

  def expect_limit(limit, max)
    expect(response).to have_http_status(:unprocessable_content)
    expect(json["error"]).to include("code" => "plan_limit_reached", "details" => { "limit" => limit, "max" => max })
  end

  it "mostra o plano, o uso e o catálogo a quem gere a cobrança" do
    within_tenant(org) { create(:lead) }
    sign_in_to(org, owner)

    get "/api/v1/plan"

    expect(response).to have_http_status(:ok)
    expect(data["current"]).to include("key" => "pilot", "label" => "Piloto", "price" => nil, "members" => 20)
    expect(data["usage"]).to eq("members" => 1, "leads" => 1, "campaigns" => 0, "messages" => 0, "integrations" => 0, "ai_credits" => 0.0)
    expect(data["plans"].map { _1.values_at("key", "price") })
      .to eq([ [ "pilot", nil ], [ "starter", 197 ], [ "growth", 397 ], [ "business", 797 ], [ "enterprise", nil ] ])
  end

  it "não oferece o piloto a quem está em outro plano" do
    org.update!(plan: "growth")
    sign_in_to(org, owner)
    get "/api/v1/plan"
    expect(data["plans"].pluck("key")).to eq(%w[starter growth business enterprise])
  end

  it "nega a quem não tem billing.manage" do
    admin = create(:user)
    add_member(org, user: admin, role: "admin")
    sign_in_to(org, admin)
    get "/api/v1/plan"
    expect(response).to have_http_status(:forbidden)
  end

  context "com o plano cheio" do
    before { sign_in_to(org, owner) }

    it "recusa o convite que passaria do limite, contando os pendentes" do
      small_plan(members: 2)
      invite("a@x.com")
      expect(response).to have_http_status(:created)
      invite("b@x.com")
      expect_limit("members", 2)
    end

    it "recusa reativar um membro, mas deixa mudar a função" do
      member = add_member(org, status: "suspended")
      small_plan(members: 1)
      put "/api/v1/memberships/#{member.id}", params: { status: "active" }, as: :json
      expect_limit("members", 1)
      put "/api/v1/memberships/#{member.id}", params: { role_id: role_in(org, "viewer").id }, as: :json
      expect(response).to have_http_status(:ok)
    end

    it "recusa lead novo, mas edita os que existem" do
      lead = within_tenant(org) { create(:lead) }
      small_plan(leads: 1)
      post "/api/v1/leads", params: { contact: { name: "Nova", legal_basis: "consent" } }, as: :json
      expect_limit("leads", 1)
      expect(within_tenant(org) { Contact.where(name: "Nova") }).to be_empty
      put "/api/v1/leads/#{lead.id}", params: { notes: "ligar amanhã" }, as: :json
      expect(response).to have_http_status(:ok)
    end

    it "recusa iniciar mais uma campanha, mas deixa pausar e retomar a que está em andamento" do
      within_tenant(org) { create(:channel_account, default: true) }
      cadence = build_cadence(org, steps: [ email_step ])
      running = build_campaign(org, cadence: cadence)
      draft = build_campaign(org, cadence: cadence, status: "draft")
      small_plan(campaigns: 1)
      post "/api/v1/campaigns/#{draft.id}/status", params: { status: "running" }, as: :json
      expect_limit("campaigns", 1)
      %w[paused running].each do |status|
        post "/api/v1/campaigns/#{running.id}/status", params: { status: status }, as: :json
        expect(response).to have_http_status(:ok)
      end
    end

    it "recusa nova integração" do
      small_plan(integrations: 0)
      post "/api/v1/channel_accounts", params: { channel: "email", provider: "sandbox", name: "Caixa",
        settings: { from_address: "a@x.com", from_name: "A" } }, as: :json
      expect_limit("integrations", 0)
    end

    it "limita os créditos de IA ao teto do plano, mesmo com um limite maior já salvo" do
      org.update!(settings: { "ai" => { "enabled" => true, "monthly_credit_limit" => 3000 } })
      small_plan(ai_credits: 100)
      get "/api/v1/ai_settings"
      expect(data).to include("monthly_credit_limit" => 100, "monthly_credit_max" => 100)
      put "/api/v1/ai_settings", params: { monthly_credit_limit: 101 }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
