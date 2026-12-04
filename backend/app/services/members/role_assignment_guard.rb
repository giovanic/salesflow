module Members
  # Impede escalada de privilégio: ninguém concede permissão que não possui,
  # e só proprietários concedem a função de proprietário.
  module RoleAssignmentGuard
    private

    def ensure_can_grant!(actor, permissions, owner_role: false)
      return if actor.owner?

      if owner_role
        raise ApplicationError::Forbidden, "Somente proprietários podem conceder a função de proprietário"
      end

      missing = Array(permissions) - actor.permission_set
      return if missing.empty?

      raise ApplicationError::Forbidden.new(
        "Você não pode conceder permissões que não possui",
        details: { missing_permissions: missing }
      )
    end

    def ensure_can_assign_role!(actor, role)
      ensure_can_grant!(actor, role.permission_set, owner_role: role.owner?)
    end
  end
end
