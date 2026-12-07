module Channels
  # Provedor simulado (desenvolvimento, demonstração e testes): e-mail sai pelo SMTP da aplicação
  # (Mailpit em desenvolvimento, ActionMailer::Base.deliveries nos testes); WhatsApp só é registrado.
  class Sandbox
    def initialize(account)
      @account = account
    end

    def test_connection = true

    def deliver(message)
      return Result.new(provider_message_id: "sandbox.#{SecureRandom.uuid}") if message.channel == "whatsapp"

      mail = Messaging::EmailBuilder.build(message)
      ActionMailer::Base.wrap_delivery_behavior(mail)
      mail.deliver!
      Result.new(provider_message_id: message.email_message_id, email_message_id: message.email_message_id)
    rescue Net::SMTPFatalError, Net::SMTPSyntaxError => e
      raise Errors::Permanent.new(e.message.strip, code: e.message[0, 3])
    rescue Net::SMTPServerBusy, *HttpClient::NETWORK_ERRORS => e
      raise Errors::Transient, "SMTP da aplicação indisponível: #{e.message}"
    end
  end
end
