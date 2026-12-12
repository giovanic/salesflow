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
      current_organization: current_organization(membership),
      membership: membership && {
        id: membership.id,
        role: { id: membership.role.id, key: membership.role.key, name: membership.role.name },
        permissions: membership.permission_set
      },
      inbox_unread: inbox_unread(membership)
    }
  end

  private

  def current_organization(membership)
    data = OrganizationSerializer.one(membership&.organization)
    return data unless membership&.can?("privacy.manage")

    data.merge(privacy_requests_pending: privacy_requests_pending(membership.organization))
  end

  # Solicitações de titulares a atender (contador ao lado de Privacidade nas configurações).
  def privacy_requests_pending(organization)
    ActsAsTenant.with_tenant(organization) { PrivacyRequest.pending.count }
  end

  # Mensagens não lidas nas conversas abertas que a pessoa vê (contador do menu).
  def inbox_unread(membership)
    return nil unless membership&.can?("inbox.read")

    # Também serializado no login, antes de haver tenant na requisição.
    ActsAsTenant.with_tenant(membership.organization) do
      context = AuthorizationContext.new(user: record, membership: membership)
      ConversationPolicy::Scope.new(context, Conversation.all).resolve.where(status: "open").sum(:unread_count)
    end
  end
end
