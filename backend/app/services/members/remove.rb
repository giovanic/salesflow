module Members
  class Remove < ApplicationService
    def initialize(actor:, membership:)
      @actor = actor
      @membership = membership
    end

    def call
      raise ApplicationError::Forbidden, "Você não pode remover a si mesmo" if @membership == @actor
      if @membership.owner? && !@actor.owner?
        raise ApplicationError::Forbidden, "Somente proprietários podem remover outro proprietário"
      end

      transaction do
        LastOwnerGuard.check!(@membership, removing: true)
        @membership.destroy!
        TeamMembership.where(user_id: @membership.user_id).delete_all
        AuditLog.record!("membership.removed", auditable: @membership,
          changeset: { user_id: @membership.user_id, role: @membership.role.key })
      end
    end
  end
end
