module Members
  class Update < ApplicationService
    include RoleAssignmentGuard

    def initialize(actor:, membership:, role_id: nil, status: nil)
      @actor = actor
      @membership = membership
      @role_id = role_id
      @status = status
    end

    def call
      raise ApplicationError::Forbidden, "Você não pode alterar a própria participação" if @membership == @actor
      if @membership.owner? && !@actor.owner?
        raise ApplicationError::Forbidden, "Somente proprietários podem alterar outro proprietário"
      end

      @membership.role = Role.find(@role_id).tap { ensure_can_assign_role!(@actor, _1) } if @role_id.present?
      @membership.status = @status if @status.present?

      transaction do
        LastOwnerGuard.check!(@membership)
        Plans::Limits.current.check!(:members) if @membership.status_changed?(to: "active")
        changes = @membership.changes.slice("role_id", "status")
        @membership.save!
        AuditLog.record!("membership.updated", auditable: @membership, changeset: changes) if changes.any?
      end
      @membership
    end
  end
end
