class AiRequestSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, feature: record.feature, status: record.status, error_code: record.error_code,
      result: record.result, params: record.params.except("pessoas"),
      lead_id: record.lead_id, conversation_id: record.conversation_id, meeting_id: record.meeting_id,
      cadence_id: record.cadence_id, reused: record.reused?, credits: record.credits,
      feedback: record.feedback, feedback_comment: record.feedback_comment, applied_at: time(record.applied_at),
      applied_action: record.applied_action, created_at: time(record.created_at), finished_at: time(record.finished_at)
    }
  end
end
