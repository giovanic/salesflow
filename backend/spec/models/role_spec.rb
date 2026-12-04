require "rails_helper"

RSpec.describe Role do
  let!(:org) { create_organization }

  it "proprietário recebe todo o catálogo, inclusive permissões futuras" do
    owner = role_in(org, "owner")
    stub_const("Permissions::ALL", Permissions::ALL + [ "nova.permissao" ])
    expect(owner.permission_set).to include("nova.permissao")
  end

  it "não exclui função do sistema" do
    within_tenant(org) do
      role = Role.find_by!(key: "viewer")
      expect(role.destroy).to be(false)
      expect(role.errors[:base].join).to match(/sistema/)
    end
  end

  it "chave é única por organização, não globalmente" do
    other = create_organization
    expect(role_in(other, "sdr").key).to eq(role_in(org, "sdr").key)
  end
end
