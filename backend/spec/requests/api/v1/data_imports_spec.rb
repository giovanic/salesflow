require "rails_helper"

RSpec.describe "Importação de planilhas", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  before { sign_in_to(org, owner) }

  def upload(file, kind:, headers: {})
    post "/api/v1/data_imports", params: { kind: kind, file: file }, headers: headers
  end

  def configure(id, mapping:, options: {})
    patch "/api/v1/data_imports/#{id}", params: { mapping: mapping, options: options }, as: :json
  end

  def start(id)
    perform_enqueued_jobs(only: DataImportJob) { post "/api/v1/data_imports/#{id}/start" }
    get "/api/v1/data_imports/#{id}"
  end

  it "importa empresas de CSV do Excel (Windows-1252, ';'), sugerindo o mapeamento pelo cabeçalho" do
    file = csv_upload([ %w[Empresa CNPJ Site Cidade UF Funcionários], [ "Padaria São João", "12.345.678/0001-90",
      "padaria.com.br", "Florianópolis", "SC", "35" ] ], separator: ";", encoding: "Windows-1252")
    upload(file, kind: "companies")

    expect(response).to have_http_status(:created)
    expect(data["headers"]).to eq(%w[Empresa CNPJ Site Cidade UF Funcionários])
    expect(data["mapping"]).to eq(%w[name document website city state size])
    expect(data["sample"].first.first).to eq("Padaria São João")

    configure(data["id"], mapping: data["mapping"])
    expect(data["preview"]).to eq([ { "line" => 2, "outcome" => "created", "values" => {
      "name" => "Padaria São João", "document" => "12.345.678/0001-90", "website" => "padaria.com.br",
      "city" => "Florianópolis", "state" => "SC", "size" => "35"
    } } ])
    expect(within_tenant(org) { Company.count }).to eq(0) # a pré-visualização não grava

    start(data["id"])
    expect(data).to include("status" => "completed", "total_rows" => 1, "created_count" => 1, "failed_count" => 0)
    company = within_tenant(org) { Company.sole }
    expect(company).to have_attributes(document: "12345678000190", domain: "padaria.com.br", size: "11-50")
    expect(within_tenant(org) { company.history_events.sole.metadata }).to eq("import_id" => data["id"])
  end

  it "importa leads de XLSX: cria empresa, contato e lead, aplica tags, responsável e base legal" do
    sdr = create(:user, email: "sdr@exemplo.com.br")
    add_member(org, user: sdr, role: "sdr")
    file = xlsx_upload([
      [ "Nome", "E-mail", "Cargo", "Empresa", "CNPJ", "Valor", "Responsável", "Tags" ],
      [ "Ana Lima", "ana@alfa.com.br", "CEO", "Alfa", 191000000000, "R$ 12.500,00", "sdr@exemplo.com.br", "Feira; VIP" ],
      [ "Bruno Reis", "bruno@beta.com.br", "CTO", "Beta", "", "", "", "" ]
    ])
    upload(file, kind: "leads")
    expect(data["mapping"]).to eq(%w[contact_name contact_email contact_job_title company_name company_document
      estimated_value owner_email tags])

    id, mapping = data.values_at("id", "mapping")
    configure(id, mapping: mapping, options: { source: "Feira 2026" })
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "details", "legal_basis")).to be_present

    configure(id, mapping: mapping, options: { source: "Feira 2026", legal_basis: "legitimate_interest" })
    expect(data["preview"].map { _1["outcome"] }).to eq(%w[created created])

    start(id)
    expect(data).to include("status" => "completed", "created_count" => 2)
    within_tenant(org) do
      ana = Lead.joins(:contact).find_by!(contacts: { email: "ana@alfa.com.br" })
      expect(ana).to have_attributes(owner_id: sdr.id, estimated_value: 12_500, source: "Feira 2026")
      expect(ana.company.document).to eq("00191000000000")
      expect(ana.tags.map(&:name)).to eq(%w[Feira VIP])
      expect(ana.contact.legal_basis).to eq("legitimate_interest")
      expect(Lead.find_by!(contact: Contact.find_by!(email: "bruno@beta.com.br")).owner_id).to be_nil
    end
  end

  it "trata duplicados conforme a estratégia e registra erros por linha" do
    within_tenant(org) { create(:contact, name: "Ana", email: "ana@alfa.com.br", job_title: nil) }
    rows = [ %w[Nome E-mail Cargo], %w[Ana ana@alfa.com.br CEO], [ "Sem e-mail válido", "nao-e-email", "" ], %w[Caio caio@x.com Dev] ]

    upload(csv_upload(rows), kind: "contacts")
    configure(data["id"], mapping: data["mapping"], options: { legal_basis: "consent" })
    start(data["id"])
    expect(data).to include("skipped_count" => 1, "created_count" => 1, "failed_count" => 1)
    expect(data["row_errors"]).to eq([ { "line" => 3, "messages" => [ "E-mail não é válido" ] } ])
    expect(within_tenant(org) { Contact.find_by!(email: "ana@alfa.com.br").job_title }).to be_nil

    upload(csv_upload(rows), kind: "contacts")
    configure(data["id"], mapping: data["mapping"], options: { legal_basis: "consent", duplicate_strategy: "update" })
    start(data["id"])
    expect(data).to include("updated_count" => 1, "skipped_count" => 1)
    expect(within_tenant(org) { Contact.find_by!(email: "ana@alfa.com.br").job_title }).to eq("CEO")
  end

  it "exige o campo obrigatório mapeado, não inicia duas vezes e respeita a Idempotency-Key" do
    file = csv_upload([ %w[Coluna], %w[Valor] ])
    upload(file, kind: "companies", headers: { "Idempotency-Key" => "abc-123" })
    id = data["id"]
    upload(csv_upload([ %w[Coluna], %w[Valor] ]), kind: "companies", headers: { "Idempotency-Key" => "abc-123" })
    expect(response).to have_http_status(:ok)
    expect(data["id"]).to eq(id)

    configure(id, mapping: [ nil ])
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "message")).to eq("Mapeie a coluna de Nome da empresa")

    configure(id, mapping: [ "name" ])
    post "/api/v1/data_imports/#{id}/start"
    expect(response).to have_http_status(:accepted)
    post "/api/v1/data_imports/#{id}/start"
    expect(response).to have_http_status(:conflict)
    expect(within_tenant(org) { AuditLog.where(action: "data_import.started").count }).to eq(1)
  end

  it "recusa formatos não suportados e arquivos sem dados" do
    upload(csv_upload([ %w[a] ], filename: "planilha.xls"), kind: "companies")
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "message")).to match(/\.xlsx/)

    upload(csv_upload([ %w[Nome] ]), kind: "companies")
    expect(json.dig("error", "message")).to match(/não tem linhas de dados/)
  end

  it "SDR não importa; gestor sem leads.assign não define responsável de outra pessoa" do
    sdr = create(:user)
    add_member(org, user: sdr, role: "sdr")
    sign_in_to(org, sdr)
    upload(csv_upload([ %w[Nome], %w[X] ]), kind: "companies")
    expect(response).to have_http_status(:forbidden)

    role = role_in(org, "sales_manager")
    role.update!(permissions: role.permissions - [ "leads.assign" ])
    manager = create(:user)
    add_member(org, user: manager, role: "sales_manager")
    sign_in_to(org, manager)
    upload(csv_upload([ %w[Nome], %w[X] ]), kind: "leads")
    configure(data["id"], mapping: [ "contact_name" ], options: { legal_basis: "consent", owner_id: sdr.id })
    expect(response).to have_http_status(:forbidden)
  end

  it "o job falha sem gravar se quem iniciou perdeu a permissão" do
    manager = create(:user)
    membership = add_member(org, user: manager, role: "sales_manager")
    sign_in_to(org, manager)
    upload(csv_upload([ %w[Nome], %w[X] ]), kind: "companies")
    id = data["id"]
    configure(id, mapping: [ "name" ])
    post "/api/v1/data_imports/#{id}/start"
    within_tenant(org) { membership.update!(role: Role.find_by!(key: "viewer")) }

    perform_enqueued_jobs(only: DataImportJob)
    import = within_tenant(org) { DataImport.find(id) }
    expect(import).to have_attributes(status: "failed", error_message: /não tem mais permissão/)
    expect(within_tenant(org) { Company.count }).to eq(0)
  end
end
