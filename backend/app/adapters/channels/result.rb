module Channels
  # O que o provedor devolve ao aceitar uma mensagem.
  Result = Data.define(:provider_message_id, :email_message_id) do
    def initialize(provider_message_id:, email_message_id: nil) = super
  end
end
