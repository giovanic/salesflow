module Privacy
  # Token assinado do link de descadastro (sem expiração: o link do e-mail precisa valer para sempre).
  # Identifica a organização, o contato e o canal; não revela o endereço.
  module UnsubscribeToken
    Target = Data.define(:organization, :contact, :channel)

    def self.generate_for_contact(contact, channel)
      verifier.generate([ contact.organization_id, contact.id, channel ], purpose: :unsubscribe)
    end

    # Target ou nil (token inválido, contato excluído).
    def self.resolve(token)
      organization_id, contact_id, channel = verifier.verified(token.to_s, purpose: :unsubscribe)
      return if organization_id.nil? || !ContactConsent::CHANNELS.include?(channel)

      organization = Organization.find_by(id: organization_id)
      return if organization.nil?

      contact = ActsAsTenant.with_tenant(organization) { Contact.find_by(id: contact_id) }
      contact && Target.new(organization: organization, contact: contact, channel: channel)
    rescue ActiveSupport::MessageVerifier::InvalidSignature, ArgumentError
      nil
    end

    def self.verifier
      @verifier ||= ActiveSupport::MessageVerifier.new(
        Rails.application.key_generator.generate_key("salesflow/unsubscribe", 64), digest: "SHA256",
        serializer: JSON, url_safe: true
      )
    end
  end
end
