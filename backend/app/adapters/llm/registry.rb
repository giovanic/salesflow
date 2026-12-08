module Llm
  # Adaptador de cada provedor. Interface comum:
  #   generate(feature:, system:, input:, schema:, max_tokens:, effort:) → Llm::Result (ou levanta Llm::Errors::*)
  module Registry
    ADAPTERS = { "anthropic" => "Llm::Anthropic", "sandbox" => "Llm::Sandbox" }.freeze

    def self.for(provider = Ai::Config.provider) = ADAPTERS.fetch(provider).constantize.new
  end
end
