require "rails_helper"

RSpec.describe "Empresas", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  before { sign_in_to(org, owner) }

  it "cria empresa normalizando CNPJ, domínio e site, com tags e histórico" do
    post "/api/v1/companies", params: {
      name: "  Acme   Ltda ", document: "12.345.678/0001-90", website: "www.acme.com.br/contato",
      state: "sp", size: "11-50", tags: [ "Enterprise", "SaaS" ]
    }, as: :json

    expect(response).to have_http_status(:created)
    expect(data).to include("name" => "Acme Ltda", "document" => "12345678000190", "domain" => "acme.com.br",
      "website" => "https://www.acme.com.br/contato", "state" => "SP")
    expect(data["tags"].map { _1["name"] }).to eq(%w[Enterprise SaaS])

    get "/api/v1/companies/#{data['id']}/history"
    expect(data.map { _1["action"] }).to eq(%w[created])
    expect(data.first.dig("actor", "id")).to eq(owner.id)
  end

  it "registra alterações e troca de tags no histórico" do
    company = within_tenant(org) { create(:company, name: "Beta") }
    patch "/api/v1/companies/#{company.id}", params: { name: "Beta S.A.", tags: [ "Quente" ] }, as: :json
    expect(response).to have_http_status(:ok)

    get "/api/v1/companies/#{company.id}/history"
    by_action = data.index_by { _1["action"] }
    expect(by_action["updated"]["changeset"]).to eq("name" => [ "Beta", "Beta S.A." ])
    expect(by_action["tags_changed"]["changeset"]).to eq("tags" => [ [], [ "Quente" ] ])
  end

  it "recusa CNPJ repetido na organização e links que não sejam http(s)" do
    within_tenant(org) { create(:company, document: "12345678000190") }
    post "/api/v1/companies", params: { name: "Outra", document: "12345678000190" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "details", "document")).to be_present

    post "/api/v1/companies", params: { name: "XSS", website: "javascript:alert(1)" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "details", "website")).to be_present
  end

  it "o mesmo CNPJ pode existir em outra organização" do
    other = create_organization
    within_tenant(other) { create(:company, document: "12345678000190") }
    post "/api/v1/companies", params: { name: "Minha", document: "12345678000190" }, as: :json
    expect(response).to have_http_status(:created)
  end

  it "busca por nome, domínio ou CNPJ, filtra por tag e pagina" do
    within_tenant(org) do
      create(:company, name: "Alfa Sistemas", domain: "alfa.io")
      create(:company, name: "Beta Comércio", document: "98765432000110").replace_tags!([ "Varejo" ])
      create(:company, name: "Gama")
    end

    get "/api/v1/companies", params: { q: "alfa" }
    expect(data.map { _1["name"] }).to eq([ "Alfa Sistemas" ])

    get "/api/v1/companies", params: { q: "98.765" }
    expect(data.map { _1["name"] }).to eq([ "Beta Comércio" ])

    tag = within_tenant(org) { Tag.find_by!(name: "Varejo") }
    get "/api/v1/companies", params: { tag_id: tag.id }
    expect(data.map { _1["name"] }).to eq([ "Beta Comércio" ])

    get "/api/v1/companies", params: { per_page: 2, sort: "name" }
    expect(data.size).to eq(2)
    expect(json.dig("meta", "pagination", "total")).to eq(3)
  end

  it "exclui empresa sem leads (desvincula contatos e registra na auditoria) e bloqueia com leads" do
    company, contact = within_tenant(org) do
      company = create(:company)
      [ company, create(:contact, company: company) ]
    end

    delete "/api/v1/companies/#{company.id}"
    expect(response).to have_http_status(:no_content)
    expect(within_tenant(org) { contact.reload.company_id }).to be_nil
    expect(within_tenant(org) { AuditLog.where(action: "company.deleted").count }).to eq(1)

    with_lead = within_tenant(org) { create(:company).tap { create(:lead, contact: nil, company: _1) } }
    delete "/api/v1/companies/#{with_lead.id}"
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "exige permissão para criar (leitor só lê)" do
    viewer = create(:user)
    add_member(org, user: viewer, role: "viewer")
    sign_in_to(org, viewer)

    get "/api/v1/companies"
    expect(response).to have_http_status(:ok)
    post "/api/v1/companies", params: { name: "Nova" }, as: :json
    expect(response).to have_http_status(:forbidden)
  end
end
