module Roles
  class Save < ApplicationService
    include Members::RoleAssignmentGuard

    def initialize(actor:, role:, attributes:)
      @actor = actor
      @role = role
      @attributes = attributes.to_h.symbolize_keys.slice(:name, :description, :permissions)
    end

    def call
      raise ApplicationError::BusinessRule, "A função de proprietário não pode ser alterada" if @role.owner?

      if @attributes.key?(:permissions)
        @attributes[:permissions] = Array(@attributes[:permissions]).map(&:to_s).uniq.sort
        added = @attributes[:permissions] - @role.permissions.to_a
        ensure_can_grant!(@actor, added)
      end

      new_record = @role.new_record?
      @role.assign_attributes(@attributes)
      changes = @role.changes.slice("name", "description", "permissions")

      transaction do
        @role.save!
        AuditLog.record!(new_record ? "role.created" : "role.updated", auditable: @role, changeset: changes)
      end
      @role
    end
  end
end
