module Ai
  # Registro dos recursos do AI Copilot. Cada recurso é uma classe em `Ai::Features::*` (ver Base).
  module Features
    REGISTRY = {
      "lead_summary" => "Ai::Features::LeadSummary"
    }.freeze

    def self.fetch(key)
      name = REGISTRY[key.to_s]
      raise ApplicationError::BusinessRule.new("Recurso de IA desconhecido", code: "validation_failed") unless name

      name.constantize
    end
  end
end
