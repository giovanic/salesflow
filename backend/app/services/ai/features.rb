module Ai
  # Registro dos recursos do AI Copilot. Cada recurso é uma classe em `Ai::Features::*` (ver Base).
  module Features
    REGISTRY = {
      "lead_summary" => "Ai::Features::LeadSummary",
      "next_action" => "Ai::Features::NextAction",
      "qualification" => "Ai::Features::Qualification",
      "conversation_analysis" => "Ai::Features::ConversationAnalysis",
      "reply_draft" => "Ai::Features::ReplyDraft",
      "cadence_step_draft" => "Ai::Features::CadenceStepDraft",
      "meeting_prep" => "Ai::Features::MeetingPrep",
      "team_insights" => "Ai::Features::TeamInsights"
    }.freeze

    def self.fetch(key)
      name = REGISTRY[key.to_s]
      raise ApplicationError::BusinessRule.new("Recurso de IA desconhecido", code: "validation_failed") unless name

      name.constantize
    end
  end
end
