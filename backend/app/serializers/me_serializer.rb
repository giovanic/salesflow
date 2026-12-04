# Estado da sessão para a SPA: usuário, organizações disponíveis e permissões na organização ativa.
class MeSerializer < ApplicationSerializer
  def as_json
    membership = context[:membership]
    {
      user: UserSerializer.one(record),
      organizations: record.memberships_across_organizations.map do |m|
        { id: m.organization.id, name: m.organization.name, slug: m.organization.slug,
          role: { key: m.role.key, name: m.role.name } }
      end,
      current_organization: OrganizationSerializer.one(membership&.organization),
      membership: membership && {
        id: membership.id,
        role: { id: membership.role.id, key: membership.role.key, name: membership.role.name },
        permissions: membership.permission_set
      }
    }
  end
end
