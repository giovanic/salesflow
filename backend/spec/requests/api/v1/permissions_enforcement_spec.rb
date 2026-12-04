require "rails_helper"

# Teste crítico 2: usuários não acessam recursos sem permissão — verificado no backend.
RSpec.describe "Permissões por função", type: :request, openapi: false do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  def sign_in_as(role)
    user = create(:user)
    add_member(org, user: user, role: role)
    sign_in_to(org, user)
    user
  end

  it "leitor vê membros mas não convida, não edita organização e não vê auditoria" do
    sign_in_as("viewer")

    get "/api/v1/memberships"
    expect(response).to have_http_status(:ok)

    post "/api/v1/invitations", params: { email: "novo@exemplo.com.br", role_id: role_in(org, "sdr").id }, as: :json
    expect(response).to have_http_status(:forbidden)
    expect(error_code).to eq("forbidden")

    patch "/api/v1/organization", params: { name: "Outra" }, as: :json
    expect(response).to have_http_status(:forbidden)

    get "/api/v1/audit_logs"
    expect(response).to have_http_status(:forbidden)
  end

  it "SDR não gerencia funções" do
    sign_in_as("sdr")
    post "/api/v1/roles", params: { name: "Nova", permissions: [ "leads.read" ] }, as: :json
    expect(response).to have_http_status(:forbidden)
  end

  it "gestor comercial não convida (sem members.manage)" do
    sign_in_as("sales_manager")
    post "/api/v1/invitations", params: { email: "n@exemplo.com.br", role_id: role_in(org, "sdr").id }, as: :json
    expect(response).to have_http_status(:forbidden)
  end

  context "como administrador" do
    before { sign_in_as("admin") }

    it "convida com funções que pode conceder" do
      post "/api/v1/invitations", params: { email: "n@exemplo.com.br", role_id: role_in(org, "sdr").id }, as: :json
      expect(response).to have_http_status(:created)
    end

    it "não concede a função de proprietário" do
      post "/api/v1/invitations", params: { email: "n@exemplo.com.br", role_id: role_in(org, "owner").id }, as: :json
      expect(response).to have_http_status(:forbidden)

      viewer = add_member(org, role: "viewer")
      patch "/api/v1/memberships/#{viewer.id}", params: { role_id: role_in(org, "owner").id }, as: :json
      expect(response).to have_http_status(:forbidden)
    end

    it "não cria função com permissão que não possui (billing.manage)" do
      post "/api/v1/roles", params: { name: "Financeiro", permissions: [ "billing.manage" ] }, as: :json
      expect(response).to have_http_status(:forbidden)
      expect(json.dig("error", "details", "missing_permissions")).to eq([ "billing.manage" ])
    end

    it "não altera nem remove o proprietário" do
      owner_membership = membership_of(owner, org)
      patch "/api/v1/memberships/#{owner_membership.id}", params: { status: "suspended" }, as: :json
      expect(response).to have_http_status(:forbidden)
      delete "/api/v1/memberships/#{owner_membership.id}"
      expect(response).to have_http_status(:forbidden)
    end

    it "não edita a função de proprietário" do
      patch "/api/v1/roles/#{role_in(org, 'owner').id}", params: { permissions: [] }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "membro suspenso perde o acesso à organização imediatamente" do
    user = sign_in_as("admin")
    get "/api/v1/memberships"
    expect(response).to have_http_status(:ok)

    within_tenant(org) { Membership.find_by!(user: user).update!(status: "suspended") }

    get "/api/v1/memberships"
    expect(response).to have_http_status(:forbidden)
    expect(error_code).to eq("organization_required")
  end

  it "membro removido perde o acesso imediatamente" do
    user = sign_in_as("admin")
    within_tenant(org) { Membership.find_by!(user: user).destroy! }

    get "/api/v1/roles"
    expect(error_code).to eq("organization_required")
  end

  it "rotas de organização exigem organização ativa" do
    user = create(:user)
    sign_in(user)
    get "/api/v1/memberships"
    expect(response).to have_http_status(:forbidden)
    expect(error_code).to eq("organization_required")
  end

  it "rotas autenticadas exigem login" do
    get "/api/v1/me"
    expect(response).to have_http_status(:unauthorized)
    expect(error_code).to eq("unauthenticated")
  end
end
