class CadenceSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, name: record.name, description: record.description, status: record.status,
      send_days: record.send_days, send_start_minute: record.send_start_minute, send_end_minute: record.send_end_minute,
      stop_on_meeting: record.stop_on_meeting, locked: record.locked?,
      steps: record.steps.map { |step| step_json(step) }, campaigns_count: context[:campaigns_count]&.fetch(record.id, 0) || 0,
      created_at: time(record.created_at), updated_at: time(record.updated_at)
    }
  end

  private

  def step_json(step)
    {
      id: step.id, position: step.position, kind: step.kind, wait_minutes: step.wait_minutes, subject: step.subject,
      body: step.body, template_name: step.template_name, template_language: step.template_language,
      template_params: step.template_params, reply_in_thread: step.reply_in_thread
    }
  end
end
