require "rails_helper"

RSpec.describe Team do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }

  before { add_member(org, user: sdr) }

  it "não aceita a mesma pessoa em duas equipes" do
    within_tenant(org) do
      create(:team, name: "Sul").team_memberships.create!(user: sdr)
      other = create(:team, name: "Norte").team_memberships.build(user: sdr)
      expect(other).not_to be_valid
      expect(other.errors[:user_id]).to be_present
    end
  end

  it "só aceita membro ativo da organização" do
    suspended = create(:user)
    add_member(org, user: suspended, status: "suspended")
    outsider = create(:user)
    add_member(create_organization, user: outsider)

    within_tenant(org) do
      team = create(:team)
      expect(team.team_memberships.build(user: suspended)).not_to be_valid
      expect(team.team_memberships.build(user: outsider)).not_to be_valid
    end
  end

  it "nome único sem diferenciar maiúsculas" do
    within_tenant(org) do
      create(:team, name: "SDR Sul")
      duplicate = build(:team, name: "sdr sul")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:name]).to be_present
    end
  end

  it "gestor precisa ser membro ativo" do
    outsider = create(:user)
    within_tenant(org) do
      expect(build(:team, manager: outsider)).not_to be_valid
      expect(build(:team, manager: sdr)).to be_valid
    end
  end
end
