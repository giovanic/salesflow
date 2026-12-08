module Privacy
  # Token do link de descadastro (sem expiração: o link do e-mail precisa valer para sempre). Leva a organização,
  # o canal e o **endereço que recebeu a mensagem**, criptografados (o link não expõe o endereço). Vale pelo
  # endereço, como a supressão: continua funcionando se o contato for excluído, e descadastra o endereço antigo
  # (não o novo) se o e-mail do contato mudar.
  module UnsubscribeToken
    Target = Data.define(:organization, :channel, :address)

    def self.generate(organization_id:, channel:, address:)
      encryptor.encrypt_and_sign([ organization_id, channel, address ], purpose: :unsubscribe)
    end

    def self.for_message(message)
      generate(organization_id: message.organization_id, channel: message.channel,
        address: Suppression.normalize_address(message.channel, message.to_address))
    end

    # Target ou nil (token inválido ou organização inexistente).
    def self.resolve(token)
      organization_id, channel, address = encryptor.decrypt_and_verify(token.to_s, purpose: :unsubscribe)
      return if organization_id.nil? || address.blank? || !ContactConsent::CHANNELS.include?(channel)

      organization = Organization.find_by(id: organization_id)
      organization && Target.new(organization: organization, channel: channel, address: address)
    rescue ActiveSupport::MessageEncryptor::InvalidMessage, ActiveSupport::MessageVerifier::InvalidSignature,
           ArgumentError, JSON::ParserError
      nil
    end

    def self.encryptor
      @encryptor ||= ActiveSupport::MessageEncryptor.new(
        Rails.application.key_generator.generate_key("salesflow/unsubscribe-address", 32),
        cipher: "aes-256-gcm", serializer: JSON, url_safe: true
      )
    end
  end
end
