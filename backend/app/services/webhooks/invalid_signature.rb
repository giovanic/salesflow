module Webhooks
  # Assinatura do provedor ausente ou diferente da esperada: nada é gravado.
  class InvalidSignature < StandardError; end
end
