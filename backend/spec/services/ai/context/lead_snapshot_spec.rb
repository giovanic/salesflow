require "rails_helper"

RSpec.describe Ai::Context::LeadSnapshot do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }

  around { |example| within_tenant(org) { example.run } }

  before { add_member(org, user: sdr, role: "sdr") }

  let(:company) do
    create(:company, name: "Acme", document: "11222333000181", phone: "1133334444", segment: "software",
      city: "São Paulo", state: "SP")
  end
  let(:contact) do
    create(:contact, name: "Ana Souza", job_title: "Diretora", email: "ana@acme.com.br", phone: "(11) 98888-7777",
      linkedin_url: "https://linkedin.com/in/ana-souza", company: company)
  end
  let(:lead) { create(:lead, owner: sdr, contact: contact, notes: "Pediu proposta") }

  def snapshot(target = lead) = described_class.call(auth_context(sdr, org), target)

  it "monta o lead com contato, empresa, atividades, mensagens, reuniões e etapas" do
    create(:activity, lead: lead, user: sdr, kind: "call", subject: "Primeira ligação", body: "Atendeu")
    ai_inbound(org, lead, body: "Tenho interesse")

    data = snapshot
    expect(data.keys).to include("lead", "contato", "empresa", "atividades", "mensagens", "reunioes", "etapas", "cadencia")
    expect(data["contato"]).to include("nome" => "Ana Souza", "cargo" => "Diretora")
    expect(data["empresa"]).to include("nome" => "Acme", "segmento" => "software", "cidade" => "São Paulo")
    expect(data["atividades"].first).to include("tipo" => "call", "assunto" => "Primeira ligação")
    expect(data["mensagens"].first).to include("direcao" => "recebida", "canal" => "email", "corpo" => "Tenho interesse")
    expect(data["etapas"]).to include(include("nome" => "Novo"))
  end

  it "nunca leva e-mail, telefone, LinkedIn ou documento" do
    ai_inbound(org, lead, body: "Oi")
    text = JSON.generate(snapshot)

    [ "ana@acme.com.br", "98888", "988887777", "linkedin.com", "11222333000181", "33334444" ].each do |secret|
      expect(text).not_to include(secret)
    end
  end

  it "aguenta lead só com empresa e sem atividades" do
    bare = create(:lead, owner: sdr, contact: nil, company: company)
    data = snapshot(bare)
    expect(data["contato"]).to be_nil
    expect(data["atividades"]).to eq([])
    expect(data["mensagens"]).to eq([])
  end

  it "corta a quantidade de atividades e o tamanho dos textos" do
    40.times { |i| create(:activity, lead: lead, user: sdr, subject: "Nota #{i}", body: "x" * 800) }
    data = snapshot
    expect(data["atividades"].size).to eq(30)
    expect(data["atividades"].first["corpo"].length).to be <= 500
  end
end
