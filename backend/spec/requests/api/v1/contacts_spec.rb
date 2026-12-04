require "rails_helper"

RSpec.describe "Contatos", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let!(:company) { within_tenant(org) { create(:company, name: "Acme") } }

  before { sign_in_to(org, owner) }

  it "cria contato com empresa e base legal (LGPD)" do
    post "/api/v1/contacts", params: {
      name: "Maria Silva", email: " Maria@Acme.com.br ", job_title: "Diretora", company_id: company.id,
      legal_basis: "legitimate_interest", source: "Evento"
    }, as: :json

    expect(response).to have_http_status(:created)
    expect(data).to include("email" => "maria@acme.com.br", "legal_basis" => "legitimate_interest")
    expect(data["company"]).to include("id" => company.id, "name" => "Acme")
  end

  it "exige base legal válida e e-mail único na organização" do
    post "/api/v1/contacts", params: { name: "Sem base" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "details", "legal_basis")).to be_present

    within_tenant(org) { create(:contact, email: "joao@acme.com.br") }
    post "/api/v1/contacts", params: { name: "João 2", email: "JOAO@acme.com.br", legal_basis: "consent" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "details", "email")).to be_present
  end

  it "registra a troca de empresa no histórico com nomes legíveis" do
    contact = within_tenant(org) { create(:contact) }
    patch "/api/v1/contacts/#{contact.id}", params: { company_id: company.id }, as: :json
    expect(response).to have_http_status(:ok)

    get "/api/v1/contacts/#{contact.id}/history"
    expect(data.first["changeset"]).to eq("company" => [ nil, "Acme" ])
  end

  it "filtra por empresa e busca por nome ou e-mail" do
    within_tenant(org) do
      create(:contact, name: "Ana", email: "ana@acme.com.br", company: company)
      create(:contact, name: "Bruno", email: "bruno@outra.com.br")
    end

    get "/api/v1/contacts", params: { company_id: company.id }
    expect(data.map { _1["name"] }).to eq([ "Ana" ])

    get "/api/v1/contacts", params: { q: "outra.com" }
    expect(data.map { _1["name"] }).to eq([ "Bruno" ])

    get "/api/v1/contacts", params: { company_id: "nao-e-uuid" }
    expect(data).to eq([])
  end

  it "não exclui contato com lead" do
    contact = within_tenant(org) { create(:lead).contact }
    delete "/api/v1/contacts/#{contact.id}"
    expect(response).to have_http_status(:unprocessable_content)
  end
end
