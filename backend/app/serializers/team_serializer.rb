# Contexto `statuses`: { user_id => status da participação na organização } (evita uma consulta por equipe).
class TeamSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, name: record.name, description: record.description,
      manager: record.manager && { id: record.manager.id, name: record.manager.name },
      auto_assign: record.auto_assign, default: record.default?,
      members: members, created_at: time(record.created_at), updated_at: time(record.updated_at)
    }
  end

  private

  def members
    statuses = context[:statuses] || {}
    record.team_memberships.sort_by { _1.user.name.downcase }.map do |membership|
      { user_id: membership.user_id, name: membership.user.name, receives_leads: membership.receives_leads,
        status: statuses.fetch(membership.user_id, "removed") }
    end
  end
end
