require "rails_helper"

RSpec.describe Cadences::Template do
  let!(:org) { create_organization }
  let(:sender) { create(:user, name: "Sofia Lima") }
  let(:company) { within_tenant(org) { create(:company, name: "Acme") } }
  let(:contact) { within_tenant(org) { create(:contact, name: "Ana Souza", job_title: "Diretora", company: company) } }

  def render(text, person = contact) = within_tenant(org) { described_class.render(text, contact: person, sender: sender) }

  it "preenche as variáveis do contato, da empresa e do remetente" do
    text = "Oi {{contato.primeiro_nome}} ({{contato.nome}}, {{contato.cargo}} na {{empresa.nome}}), aqui é {{remetente.nome}}."
    expect(render(text)).to eq("Oi Ana (Ana Souza, Diretora na Acme), aqui é Sofia Lima.")
  end

  it "usa o valor padrão quando falta o dado" do
    nameless = within_tenant(org) { create(:contact, name: "Ana", job_title: nil) }
    expect(render("Cargo: {{contato.cargo|não informado}}; empresa: {{ empresa.nome | sua empresa }}", nameless))
      .to eq("Cargo: não informado; empresa: sua empresa")
  end

  it "sem padrão e sem dado, fica vazio" do
    nameless = within_tenant(org) { create(:contact, name: "Ana", job_title: nil) }
    expect(render("[{{contato.cargo}}]", nameless)).to eq("[]")
  end

  it "assinatura vem da caixa do remetente e, sem ela, do nome" do
    expect(render("{{remetente.assinatura}}")).to eq("Sofia Lima")
    add_member(org, user: sender)
    within_tenant(org) { create(:channel_account, user: sender, settings: { "signature" => "Sofia — Acme Vendas" }) }
    expect(render("{{remetente.assinatura}}")).to eq("Sofia — Acme Vendas")
  end

  it "aponta variáveis desconhecidas" do
    expect(described_class.unknown_variables("Oi {{contato.idade}} {{contato.nome}} {{x}}")).to eq(%w[contato.idade x])
  end
end
