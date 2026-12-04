# Define a organização ativa a partir da sessão no servidor — nunca de parâmetro enviado pelo cliente.
# A participação é revalidada a cada requisição: membro removido ou suspenso perde o acesso na hora.
module TenantContext
  extend ActiveSupport::Concern

  included do
    before_action :set_tenant
  end

  private

  def set_tenant
    organization_id = Current.session&.current_organization_id
    return unless organization_id

    membership = Current.user.membership_in(organization_id)
    if membership&.organization&.active?
      Current.membership = membership
      Current.organization = membership.organization
      ActsAsTenant.current_tenant = membership.organization
    else
      Current.session.update!(current_organization: nil)
    end
  end

  def require_organization!
    raise ApplicationError::OrganizationRequired unless Current.organization
  end

  def pundit_user
    AuthorizationContext.new(user: Current.user, membership: Current.membership)
  end
end
