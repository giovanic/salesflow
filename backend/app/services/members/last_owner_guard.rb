module Members
  # A organização nunca pode ficar sem proprietário ativo.
  module LastOwnerGuard
    MESSAGE = "A organização precisa de pelo menos um proprietário ativo".freeze

    def self.check!(membership, removing: false)
      was_active_owner = Role.find(membership.role_id_in_database || membership.role_id).owner? &&
        (membership.status_in_database || membership.status) == "active"
      return unless was_active_owner

      stays_active_owner = !removing && membership.owner? && membership.active?
      return if stays_active_owner

      # Trava as linhas de proprietários para evitar corrida entre duas remoções simultâneas.
      active_owner_ids = Membership.owners.active.lock.pluck(:id)
      return if (active_owner_ids - [ membership.id ]).any?

      raise ApplicationError::BusinessRule, MESSAGE
    end
  end
end
