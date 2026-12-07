module Distribution
  # Rodízio dos leads entre os membros de uma equipe. Precisa rodar dentro da transação que grava o
  # lead: trava a linha da equipe (duas criações simultâneas não escolhem a mesma pessoa em sequência)
  # e avança o ponteiro `last_assigned_user_id`.
  module RoundRobin
    module_function

    # Membros que recebem leads e estão ativos na organização, em ordem estável (por user_id).
    def eligible_user_ids(team)
      team.team_memberships.where(receives_leads: true)
        .where(user_id: Membership.active.select(:user_id))
        .order(:user_id).pluck(:user_id)
    end

    def next_owner(team)
      raise ArgumentError, "RoundRobin.next_owner precisa de uma transação" unless Team.connection.transaction_open?

      team.lock!
      take(team, 1).first
    end

    # Os próximos `count` responsáveis (com repetição, em ciclo) e o ponteiro avançado. Vazio sem elegíveis.
    def take(team, count)
      ids = eligible_user_ids(team)
      return [] if ids.empty?

      start = ids.index { _1 > team.last_assigned_user_id.to_s } || 0
      picks = Array.new(count) { |i| ids[(start + i) % ids.size] }
      team.update_columns(last_assigned_user_id: picks.last)
      picks
    end
  end
end
