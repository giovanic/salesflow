class MessageSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, direction: record.direction, channel: record.channel, status: record.status,
      subject: record.subject, body: record.body, template_name: record.template_name,
      template_params: record.template_params, from_address: record.from_address, to_address: record.to_address,
      sent_by: record.sent_by && { id: record.sent_by.id, name: record.sent_by.name },
      error_code: record.error_code, error_message: record.error_message, step_run_id: record.step_run_id,
      created_at: time(record.created_at), sent_at: time(record.sent_at), delivered_at: time(record.delivered_at),
      read_at: time(record.read_at), received_at: time(record.received_at)
    }
  end
end
