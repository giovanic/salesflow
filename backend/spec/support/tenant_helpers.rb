# Organizações de teste são criadas pelo mesmo serviço da aplicação (funções padrão + proprietário).
module TenantHelpers
  def create_organization(owner: create(:user), name: "Org #{SecureRandom.hex(3)}")
    Organizations::Create.call(user: owner, attributes: { name: name })
  end

  def add_member(organization, user: create(:user), role: "sdr", status: "active")
    ActsAsTenant.with_tenant(organization) do
      Membership.create!(user: user, role: Role.find_by!(key: role), status: status)
    end
  end

  def role_in(organization, key)
    ActsAsTenant.with_tenant(organization) { Role.find_by!(key: key) }
  end

  def membership_of(user, organization)
    ActsAsTenant.with_tenant(organization) { Membership.includes(:role).find_by!(user: user) }
  end

  def within_tenant(organization, &) = ActsAsTenant.with_tenant(organization, &)
end
