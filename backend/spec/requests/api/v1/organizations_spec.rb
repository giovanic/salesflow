require "rails_helper"

RSpec.describe "Organizações", type: :request do
  let(:user) { create(:user) }

  before { sign_in(user) }

  it "cria organização com funções padrão, torna o criador proprietário e a ativa" do
    post "/api/v1/organizations", params: { name: "Acme Vendas", segment: "software", company_size: "11-50" }, as: :json

    expect(response).to have_http_status(:created)
    org = Organization.find(data.dig("current_organization", "id"))
    expect(org.slug).to eq("acme-vendas")
    expect(data.dig("membership", "role", "key")).to eq("owner")
    within_tenant(org) do
      expect(Role.pluck(:key)).to match_array(Permissions::SYSTEM_ROLES.keys)
      expect(Role.where(system: true).count).to eq(6)
    end
    expect(AuditLog.where(organization: org, action: "organization.created")).to exist
  end

  it "valida dados da organização" do
    post "/api/v1/organizations", params: { name: "A", document: "123" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "details").keys).to include("name", "document")
  end

  it "lista só as organizações do usuário e troca a ativa" do
    mine = create_organization(owner: user, name: "Minha")
    other = create_organization(owner: user, name: "Outra minha")
    create_organization(name: "Alheia")

    get "/api/v1/organizations"
    expect(data.map { _1["name"] }).to eq([ "Minha", "Outra minha" ])

    switch_to(other)
    expect(data.dig("current_organization", "id")).to eq(other.id)
    get "/api/v1/organization"
    expect(data["id"]).to eq(other.id)
    switch_to(mine)
    expect(data.dig("current_organization", "id")).to eq(mine.id)
  end

  it "conclui o onboarding e audita a alteração" do
    org = create_organization(owner: user)
    switch_to(org)

    patch "/api/v1/organization", params: { onboarding_completed: true, timezone: "America/Manaus" }, as: :json
    expect(data).to include("onboarding_completed" => true, "timezone" => "America/Manaus")
    expect(AuditLog.where(organization: org, action: "organization.updated")).to exist
  end

  it "não lista organização suspensa e não deixa ativá-la" do
    org = create_organization(owner: user)
    org.update!(status: "suspended")

    get "/api/v1/organizations"
    expect(data).to be_empty
    switch_to(org)
    expect(response).to have_http_status(:not_found)
  end
end
