module Analytics
  # Uma linha por pessoa com os números do período e, quando o período é exatamente uma semana ou um
  # mês, as metas individuais com o progresso. Pessoas: o público pedido; para a organização inteira,
  # quem está ativo numa equipe mais qualquer um com número diferente de zero (inclusive quem já saiu).
  class Productivity < ApplicationService
    def initialize(period:, audience:)
      @period = period
      @audience = audience
    end

    def call
      counts = Counter.call(period: @period, user_ids: @audience.user_ids)
      ids = user_ids(counts)
      names = User.where(id: ids).pluck(:id, :name).to_h
      teams = TeamMembership.where(user_id: ids).includes(:team).to_h { [ _1.user_id, _1.team ] }
      goals = goals_by_user(ids)

      ids.filter_map do |id|
        next unless names[id]

        metrics = Counter::KEYS.index_with { counts.dig(id, _1) || 0 }
        { user: { id: id, name: names[id] }, team: teams[id] && { id: teams[id].id, name: teams[id].name },
          metrics: metrics, goals: goals.fetch(id, []).map { goal_row(_1, metrics) } }
      end.sort_by { _1[:user][:name].downcase }
    end

    private

    def user_ids(counts)
      return @audience.user_ids unless @audience.all?

      in_teams = TeamMembership.where(user_id: Membership.active.select(:user_id)).pluck(:user_id)
      (in_teams + counts.keys).uniq
    end

    def goals_by_user(ids)
      period = @period.goal_period
      return {} unless period

      Goal.where(period: period, starts_on: @period.from, user_id: ids)
        .sort_by { METRIC_KEYS.index(_1.metric) }.group_by(&:user_id)
    end

    def goal_row(goal, metrics)
      progress = metrics[goal.metric]
      { metric: goal.metric, target: goal.target, progress: progress, percent: progress * 100 / goal.target }
    end
  end
end
