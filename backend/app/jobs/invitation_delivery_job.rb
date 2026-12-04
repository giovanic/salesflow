# Gera o token do convite dentro do job (o token em claro nunca vai para a fila) e envia o e-mail.
class InvitationDeliveryJob < TenantJob
  queue_as :critical

  def perform(_organization_id, invitation_id)
    invitation = Invitation.find(invitation_id)
    return if invitation.accepted_at || invitation.revoked_at

    token = invitation.regenerate_token!
    InvitationMailer.invite(invitation, token).deliver_now
  end
end
