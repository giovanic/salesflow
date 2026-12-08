class ActivitySerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, kind: record.kind, subject: record.subject, body: record.body, outcome: record.outcome,
      occurred_at: time(record.occurred_at), due_at: time(record.due_at), completed_at: time(record.completed_at),
      lead_id: record.lead_id, contact_id: record.contact_id, company_id: record.company_id,
      user: record.user && { id: record.user.id, name: record.user.name },
      mine: record.user_id.present? && record.user_id == context[:user_id],
      cadence_step_run_id: record.cadence_step_run_id, call_phone: call_phone,
      created_at: time(record.created_at)
    }
  end

  private

  # Tarefa de passo de ligação: o telefone do contato, para ligar e registrar o resultado dali mesmo.
  def call_phone
    return unless record.task? && record.cadence_step_run_id && record.cadence_step_run&.step&.kind == "call"

    record.contact&.phone
  end
end
