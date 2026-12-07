module Analytics
  # Quanto cada meta já atingiu no próprio período: { goal_id => número }. Meta de equipe soma os
  # resultados de quem está na equipe hoje (a composição passada não é guardada).
  class GoalProgress < ApplicationService
    def initialize(goals, time_zone:)
      @goals = goals.to_a
      @time_zone = time_zone
    end

    def call
      members = TeamMembership.where(team_id: @goals.filter_map(&:team_id)).pluck(:team_id, :user_id)
        .group_by(&:first).transform_values { |pairs| pairs.map(&:last) }

      @goals.group_by { [ _1.period, _1.starts_on ] }.each_with_object({}) do |(_, goals), progress|
        period = Period.for_goal(goals.first, time_zone: @time_zone)
        user_ids = goals.flat_map { _1.user_id ? [ _1.user_id ] : members.fetch(_1.team_id, []) }.uniq
        counts = Counter.call(period: period, user_ids: user_ids)
        goals.each do |goal|
          ids = goal.user_id ? [ goal.user_id ] : members.fetch(goal.team_id, [])
          progress[goal.id] = ids.sum { counts.dig(_1, goal.metric) || 0 }
        end
      end
    end
  end
end
