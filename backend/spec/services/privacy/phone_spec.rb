require "rails_helper"

RSpec.describe Privacy::Phone do
  it "normaliza os formatos comuns do mesmo número para E.164" do
    values = [ "(11) 98888-7777", "+55 11 988887777", "11988887777", "55 (11) 98888-7777", "011 98888-7777" ]
    expect(values.map { |value| described_class.e164(value) }.uniq).to eq([ "+5511988887777" ])
  end

  it "aceita fixo com DDD" do
    expect(described_class.e164("(21) 3333-4444")).to eq("+552133334444")
  end

  it "mantém números internacionais com +" do
    expect(described_class.e164("+1 (415) 555-0100")).to eq("+14155550100")
  end

  it "devolve nil para números curtos ou vazios" do
    expect(described_class.e164("98888-7777")).to be_nil
    expect(described_class.e164(nil)).to be_nil
    expect(described_class.e164("")).to be_nil
  end
end
