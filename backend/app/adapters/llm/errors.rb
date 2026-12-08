module Llm
  # Falhas dos adaptadores, já classificadas para o pedido de IA.
  module Errors
    class Base < StandardError; end
    # Provedor fora do ar, sobrecarregado ou lento (depois das re-tentativas da gem).
    class Unavailable < Base; end
    # O modelo se recusou a responder.
    class Refused < Base; end
    # Saída cortada, que não é JSON ou fora do esquema.
    class InvalidOutput < Base; end
    # Chave ausente, recusada ou sem permissão: problema de configuração da plataforma.
    class Misconfigured < Base; end
  end
end
