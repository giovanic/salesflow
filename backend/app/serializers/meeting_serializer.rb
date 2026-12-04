# Contexto `policy_context` (o pundit_user): quando presente, inclui `can_edit`.
class MeetingSerializer < ApplicationSerializer
  def as_json
    json = {
      id: record.id, lead: { id: record.lead.id, name: record.lead.display_name },
      booked_by: person(record.booked_by), assigned_to: person(record.assigned_to),
      scheduled_at: time(record.scheduled_at), duration_minutes: record.duration_minutes,
      location: record.location, notes: record.notes, status: record.status, outcome: record.outcome,
      canceled_reason: record.canceled_reason, status_changed_at: time(record.status_changed_at),
      created_at: time(record.created_at), updated_at: time(record.updated_at)
    }
    json[:can_edit] = MeetingPolicy.new(context[:policy_context], record).update? if context[:policy_context]
    json
  end

  private

  def person(user) = user && { id: user.id, name: user.name }
end
