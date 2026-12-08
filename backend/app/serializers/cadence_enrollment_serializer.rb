# Contexto `policy_context` (o pundit_user): quando presente, inclui `can_change`.
class CadenceEnrollmentSerializer < ApplicationSerializer
  def as_json
    step = record.status.in?(CadenceEnrollment::RUNNING) ? record.next_step : nil
    json = {
      id: record.id, status: record.status, stop_reason: record.stop_reason, current_position: record.current_position,
      next_run_at: time(record.next_run_at), stopped_at: time(record.stopped_at), completed_at: time(record.completed_at),
      campaign: { id: record.campaign.id, name: record.campaign.name, status: record.campaign.status },
      cadence: { id: record.cadence.id, name: record.cadence.name, steps_count: record.cadence.steps.size },
      lead: { id: record.lead.id, name: record.lead.display_name },
      next_step: step && { position: step.position, kind: step.kind, subject: step.subject, wait_minutes: step.wait_minutes },
      created_at: time(record.created_at)
    }
    json[:can_change] = CadenceEnrollmentPolicy.new(context[:policy_context], record).status? if context[:policy_context]
    json
  end
end
