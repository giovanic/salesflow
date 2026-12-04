require "rails_helper"

RSpec.describe "Guarda de último proprietário" do
  let(:alice) { create(:user) }
  let!(:org) { create_organization(owner: alice) }
  let!(:bob_membership) { add_member(org, role: "owner") }

  # Corrida: dois proprietários rebaixam um ao outro ao mesmo tempo. O segundo pedido
  # chega com o estado antigo em memória (ainda "proprietário") e precisa ser barrado.
  it "impede que dois rebaixamentos cruzados deixem a organização sem proprietário" do
    within_tenant(org) do
      alice_membership = Membership.find_by!(user: alice)
      stale_bob = Membership.find(bob_membership.id)
      admin_role = Role.find_by!(key: "admin")

      Members::Update.call(actor: alice_membership, membership: Membership.find(bob_membership.id), role_id: admin_role.id)

      expect do
        Members::Update.call(actor: stale_bob, membership: Membership.find(alice_membership.id), role_id: admin_role.id)
      end.to raise_error(ApplicationError::BusinessRule, /pelo menos um proprietário/)

      expect(Membership.owners.active.pluck(:user_id)).to eq([ alice.id ])
    end
  end

  it "impede remoção cruzada do último proprietário ativo" do
    within_tenant(org) do
      alice_membership = Membership.find_by!(user: alice)
      stale_bob = Membership.find(bob_membership.id)

      Members::Remove.call(actor: alice_membership, membership: Membership.find(bob_membership.id))
      expect { Members::Remove.call(actor: stale_bob, membership: alice_membership) }
        .to raise_error(ApplicationError::BusinessRule)
    end
  end

  it "permite rebaixar um proprietário quando há outro ativo" do
    within_tenant(org) do
      alice_membership = Membership.find_by!(user: alice)
      expect do
        Members::Update.call(actor: alice_membership, membership: bob_membership, status: "suspended")
      end.not_to raise_error
    end
  end
end
