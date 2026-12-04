require "rails_helper"

RSpec.describe Organization do
  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_length_of(:name).is_at_least(2).is_at_most(120) }

  it "gera slug único a partir do nome" do
    first = described_class.create!(name: "Ação Comercial")
    second = described_class.create!(name: "Ação Comercial")
    expect(first.slug).to eq("acao-comercial")
    expect(second.slug).to match(/\Aacao-comercial-[a-z0-9]{5}\z/)
  end

  it "normaliza CNPJ para dígitos e exige 14" do
    expect(described_class.new(name: "X1", document: "12.345.678/0001-90").tap(&:validate).document).to eq("12345678000190")
    expect(described_class.new(name: "X1", document: "123")).not_to be_valid
  end

  it "aceita fusos IANA do Brasil" do
    expect(described_class.new(name: "X1", timezone: "America/Manaus")).to be_valid
    expect(described_class.new(name: "X1", timezone: "Marte/Olympus")).not_to be_valid
  end
end
