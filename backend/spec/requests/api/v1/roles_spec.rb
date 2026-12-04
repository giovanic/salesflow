require "rails_helper"

RSpec.describe "Funções e permissões", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  before { sign_in_to(org, owner) }

  it "lista o catálogo de permissões agrupado" do
    get "/api/v1/permissions"
    keys = data.flat_map { |group| group["permissions"].map { _1["key"] } }
    expect(keys).to match_array(Permissions::ALL)
  end

  it "lista funções com contagem de membros e marca a de proprietário como não editável" do
    add_member(org, role: "sdr")
    get "/api/v1/roles"
    by_key = data.index_by { _1["key"] }
    expect(by_key["owner"]).to include("editable" => false, "members_count" => 1)
    expect(by_key["sdr"]).to include("editable" => true, "members_count" => 1)
  end

  it "cria, edita e exclui função personalizada" do
    post "/api/v1/roles", params: { name: "Qualificador", permissions: %w[leads.read leads.manage] }, as: :json
    expect(response).to have_http_status(:created)
    id = data["id"]

    patch "/api/v1/roles/#{id}", params: { permissions: %w[leads.read] }, as: :json
    expect(data["permissions"]).to eq(%w[leads.read])

    delete "/api/v1/roles/#{id}"
    expect(response).to have_http_status(:no_content)
  end

  it "edita permissões de função do sistema, mas não a exclui" do
    sdr = role_in(org, "sdr")
    patch "/api/v1/roles/#{sdr.id}", params: { permissions: %w[leads.read] }, as: :json
    expect(response).to have_http_status(:ok)

    delete "/api/v1/roles/#{sdr.id}"
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "não exclui função em uso" do
    post "/api/v1/roles", params: { name: "Temporária", permissions: [] }, as: :json
    role = within_tenant(org) { Role.find(data["id"]) }
    add_member(org, role: role.key)

    delete "/api/v1/roles/#{role.id}"
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "message")).to match(/em uso/)
  end
end
