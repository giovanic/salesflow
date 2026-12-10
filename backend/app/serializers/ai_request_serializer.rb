class AiRequestSerializer < ApplicationSerializer
  PSEUDONYM = /\bP(\d+)\b/

  def as_json
    {
      id: record.id, feature: record.feature, status: record.status, error_code: record.error_code,
      result: result, params: record.params.except("pessoas"),
      lead_id: record.lead_id, conversation_id: record.conversation_id, meeting_id: record.meeting_id,
      cadence_id: record.cadence_id, reused: record.reused?, credits: record.credits,
      feedback: record.feedback, feedback_comment: record.feedback_comment, applied_at: time(record.applied_at),
      applied_action: record.applied_action, created_at: time(record.created_at), finished_at: time(record.finished_at)
    }
  end

  private

  # Nos insights, a IA viu as pessoas como P1, P2…; aqui elas voltam a ter nome (params["pessoas"]: P→id).
  def result
    people = record.params["pessoas"]
    return record.result if record.result.blank? || people.blank?

    names = User.where(id: people.values).pluck(:id, :name).to_h
    record.result.transform_values do |items|
      next items unless items.is_a?(Array)

      items.map do |item|
        next item unless item.is_a?(Hash) && item["texto"].is_a?(String)

        item.merge("texto" => item["texto"].gsub(PSEUDONYM) { names[people[Regexp.last_match(0)]] || Regexp.last_match(0) })
      end
    end
  end
end
