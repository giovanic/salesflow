module Roles
  class Destroy < ApplicationService
    def initialize(role:)
      @role = role
    end

    def call
      if Membership.exists?(role_id: @role.id) || Invitation.pending.exists?(role_id: @role.id)
        raise ApplicationError::BusinessRule, "Função em uso por membros ou convites pendentes"
      end

      transaction do
        unless @role.destroy
          raise ApplicationError::BusinessRule, @role.errors.full_messages.to_sentence
        end
        AuditLog.record!("role.deleted", auditable: @role, changeset: { key: @role.key })
      end
    end
  end
end
