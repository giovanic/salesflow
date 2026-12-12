module Members
  class Invite < ApplicationService
    include RoleAssignmentGuard

    def initialize(actor:, email:, role_id:)
      @actor = actor
      @email = email.to_s.strip.downcase
      @role_id = role_id
    end

    def call
      role = Role.find(@role_id)
      ensure_can_assign_role!(@actor, role)
      ensure_not_member!

      invitation = transaction do
        close_expired_invitation!
        Plans::Limits.current.check!(:members)
        invitation = Invitation.create!(email: @email, role: role, invited_by: @actor.user)
        AuditLog.record!("invitation.created", auditable: invitation,
          changeset: { email: @email, role: role.key })
        invitation
      end

      InvitationDeliveryJob.perform_later(invitation.organization_id, invitation.id)
      invitation
    end

    private

    def ensure_not_member!
      return unless Membership.joins(:user).exists?(users: { email: @email })

      raise ApplicationError::Conflict, "Esta pessoa já é membro da organização"
    end

    # Um convite aberto (nem aceito nem revogado) bloqueia outro para o mesmo e-mail.
    # Se já expirou, é revogado para dar lugar ao novo; se ainda vale, é conflito.
    def close_expired_invitation!
      open = Invitation.where(email: @email, accepted_at: nil, revoked_at: nil).first
      return unless open
      raise ApplicationError::Conflict, "Já existe um convite pendente para este e-mail" if open.pending?

      open.update!(revoked_at: Time.current)
    end
  end
end
