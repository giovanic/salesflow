module Channels
  # Classificação das falhas de provedor, que decide o que o envio faz (ver Messaging::Deliver):
  # Transient → tenta de novo com espera crescente; Permanent → falha sem nova tentativa;
  # AuthFailed → a conta vai para "error" e a fila dela espera a reconexão.
  module Errors
    class Base < StandardError
      attr_reader :code

      def initialize(message = nil, code: nil)
        @code = code
        super(message)
      end
    end

    class Transient < Base; end
    class Permanent < Base; end
    class AuthFailed < Base; end
  end
end
