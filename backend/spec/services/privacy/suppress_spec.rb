require "rails_helper"

RSpec.describe Privacy::Suppress do
  let!(:org) { create_organization(owner: create(:user)) }

  around { |example| within_tenant(org) { example.run } }

  it "acha a supressão anonimizada pelo resumo, sem criar outra linha" do
    digest = Privacy::AddressDigest.call(org.id, "email", "ana@x.com")
    anonymized = Suppression.create!(channel: "email", address: nil, address_digest: digest, reason: "erasure")

    result = nil
    expect { result = described_class.call(channel: "email", address: " Ana@X.com ", reason: "manual") }
      .not_to change(Suppression, :count)

    expect(result).to eq(anonymized)
    expect(result).to be_anonymized
  end
end
