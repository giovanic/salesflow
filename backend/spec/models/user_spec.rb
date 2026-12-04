require "rails_helper"

RSpec.describe User do
  subject { build(:user) }

  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_length_of(:password).is_at_least(10).is_at_most(72) }

  it "normaliza e-mail e não aceita duplicado com caixa diferente" do
    create(:user, email: "Ana@Exemplo.com.br")
    expect(build(:user, email: " ana@exemplo.COM.br ")).not_to be_valid
  end

  it "lista participações de todas as organizações ativas, sem depender de tenant" do
    user = create(:user)
    active = create_organization(owner: user, name: "Ativa")
    suspended = create_organization(owner: user, name: "Suspensa")
    suspended.update!(status: "suspended")

    expect(user.memberships_across_organizations.map(&:organization)).to eq([ active ])
  end
end
