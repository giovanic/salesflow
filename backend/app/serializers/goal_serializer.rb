# Contexto `progress`: { goal_id => número atingido } (Analytics::GoalProgress); sem ele, progresso nulo.
class GoalSerializer < ApplicationSerializer
  def as_json
    progress = context[:progress]&.fetch(record.id, 0)
    {
      id: record.id, metric: record.metric, period: record.period, starts_on: record.starts_on.iso8601,
      target: record.target, user: record.user && { id: record.user.id, name: record.user.name },
      team: record.team && { id: record.team.id, name: record.team.name },
      progress: progress, percent: progress && (progress * 100 / record.target),
      created_at: time(record.created_at), updated_at: time(record.updated_at)
    }
  end
end
