module Teams
  # Exclui a equipe: os membros ficam sem equipe e, se era a equipe padrão, a organização fica sem
  # padrão (a FK zera `default_team_id`), o que desliga a distribuição automática.
  class Destroy < ApplicationService
    def initialize(team:)
      @team = team
    end

    def call
      transaction do
        was_default = @team.default?
        @team.destroy!
        AuditLog.record!("team.destroyed", auditable: @team,
          changeset: { name: @team.name, default: was_default || nil }.compact)
      end
    end
  end
end
