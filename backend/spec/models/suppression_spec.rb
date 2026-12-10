require "rails_helper"

RSpec.describe Suppression do
  let!(:org) { create_organization(owner: create(:user)) }

  around { |example| within_tenant(org) { example.run } }

  it "grava o resumo ao criar com endereço" do
    suppression = described_class.create!(channel: "email", address: "ana@x.com", reason: "manual")
    expect(suppression.address_digest).to eq(Privacy::AddressDigest.call(org.id, "email", "ana@x.com"))
    expect(suppression).not_to be_anonymized
  end

  it "vale pelo resumo mesmo sem o endereço, em qualquer formato digitado" do
    digest = Privacy::AddressDigest.call(org.id, "email", "ana@x.com")
    described_class.create!(channel: "email", address: nil, address_digest: digest, reason: "erasure")

    expect(described_class.suppressed?("email", " Ana@X.com ")).to be(true)
    expect(described_class.suppressed?("email", "outra@x.com")).to be(false)
    expect(described_class.last).to be_anonymized
  end

  it "é inválida sem endereço e sem resumo" do
    suppression = described_class.new(channel: "email", reason: "manual")
    expect(suppression).not_to be_valid
  end
end
