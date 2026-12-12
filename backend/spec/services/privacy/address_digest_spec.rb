require "rails_helper"

RSpec.describe Privacy::AddressDigest do
  let(:org_id) { SecureRandom.uuid }

  it "dá o mesmo resumo para e-mail com maiúsculas e espaços" do
    expect(described_class.call(org_id, "email", " Ana@X.com ")).to eq(described_class.call(org_id, "email", "ana@x.com"))
  end

  it "dá o mesmo resumo para telefone em formatos diferentes" do
    expect(described_class.call(org_id, "whatsapp", "(11) 98888-7777"))
      .to eq(described_class.call(org_id, "whatsapp", "+5511988887777"))
  end

  it "dá resumos diferentes por organização e por canal" do
    expect(described_class.call(org_id, "email", "a@x.com")).not_to eq(described_class.call(SecureRandom.uuid, "email", "a@x.com"))
    expect(described_class.call(org_id, "whatsapp", "+5511988887777")).not_to eq(described_class.call(org_id, "phone", "+5511988887777"))
  end

  it "devolve nil para endereço inválido" do
    expect(described_class.call(org_id, "email", "não é e-mail")).to be_nil
  end
end
