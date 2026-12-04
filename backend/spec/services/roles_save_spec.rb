require "rails_helper"

RSpec.describe Roles::Save do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  it "cria função personalizada com chave derivada do nome e permissões ordenadas" do
    within_tenant(org) do
      role = described_class.call(actor: membership_of(owner, org), role: Role.new,
        attributes: { name: "Pré-vendas Sênior", permissions: %w[leads.read companies.read leads.read] })
      expect(role.key).to eq("pre_vendas_senior")
      expect(role.permissions).to eq(%w[companies.read leads.read])
      expect(role).not_to be_system
    end
  end

  it "recusa permissão inexistente" do
    within_tenant(org) do
      expect do
        described_class.call(actor: membership_of(owner, org), role: Role.new,
          attributes: { name: "X", permissions: %w[tudo.liberado] })
      end.to raise_error(ActiveRecord::RecordInvalid, /desconhecidas/)
    end
  end

  it "gestor pode remover permissões que não tem de uma função, mas não adicioná-las" do
    manager = add_member(org, role: "sales_manager")
    within_tenant(org) do
      admin_like = described_class.call(actor: membership_of(owner, org), role: Role.new,
        attributes: { name: "Quase admin", permissions: %w[leads.read members.manage] })

      expect do
        described_class.call(actor: manager, role: admin_like, attributes: { permissions: %w[leads.read] })
      end.not_to raise_error

      expect do
        described_class.call(actor: manager, role: admin_like, attributes: { permissions: %w[leads.read roles.manage] })
      end.to raise_error(ApplicationError::Forbidden)
    end
  end
end
