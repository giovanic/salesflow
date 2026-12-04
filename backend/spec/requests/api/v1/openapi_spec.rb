require "rails_helper"

RSpec.describe "Especificação OpenAPI", type: :request, openapi: false do
  it "é servida sem login e cobre as rotas do CRM" do
    get "/api/v1/openapi.yaml"
    expect(response).to have_http_status(:ok)
    spec = YAML.safe_load(response.body)
    expect(spec["openapi"]).to start_with("3.")
    expect(spec["paths"].keys).to include("/api/v1/leads", "/api/v1/companies/{id}", "/api/v1/data_imports/{id}/start")
  end
end
