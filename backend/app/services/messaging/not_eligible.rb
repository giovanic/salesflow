module Messaging
  # Contato não pode receber neste canal (motivos de Privacy::Eligibility).
  class NotEligible < ApplicationError::BusinessRule
    REASONS = { "no_address" => "O contato não tem endereço para este canal",
                "opted_out" => "O contato pediu para não receber mensagens neste canal",
                "suppressed" => "O endereço está na lista de descadastros",
                "no_consent" => "O contato não deu consentimento para WhatsApp",
                "no_channel_account" => "Nenhuma conta ativa para enviar por este canal" }.freeze

    attr_reader :reason

    def initialize(reason)
      @reason = reason
      super(REASONS.fetch(reason, "O contato não pode receber esta mensagem"), code: "not_eligible",
        details: { reason: reason })
    end
  end
end
