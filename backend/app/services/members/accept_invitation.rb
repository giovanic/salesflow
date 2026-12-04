module Members
  class AcceptInvitation < ApplicationService
    def initialize(user:, token:)
      @user = user
      @token = token
    end

    def call
      invitation = Invitation.find_by_token(@token)
      raise ApplicationError::InvalidToken, "Convite inválido ou expirado" unless invitation&.pending?
      raise ApplicationError::InvalidToken, "Organização indisponível" unless invitation.organization.active?
      unless invitation.email == @user.email
        raise ApplicationError::Forbidden, "Este convite foi enviado para outro e-mail"
      end

      ActsAsTenant.with_tenant(invitation.organization) do
        transaction do
          invitation.lock!
          raise ApplicationError::InvalidToken, "Convite já utilizado" unless invitation.pending?

          membership = Membership.find_by(user: @user) ||
            Membership.create!(user: @user, role: invitation.role, invited_by: invitation.invited_by)
          invitation.update!(accepted_at: Time.current, accepted_by: @user)
          AuditLog.record!("invitation.accepted", auditable: invitation, organization: invitation.organization)
          membership
        end
      end
    end
  end
end
