module Privacy
  # Inclui o endereço na lista de supressão (idempotente), marca opted_out no canal de todo contato com
  # aquele endereço e interrompe as cadências desses contatos.
  class Suppress < ApplicationService
    SOURCES = { "unsubscribed" => "Descadastro", "bounced" => "E-mail devolvido (bounce)",
                "complained" => "Marcado como spam", "manual" => "Incluído na lista de supressão",
                "whatsapp_opt_out" => "Pediu para sair pelo WhatsApp" }.freeze

    def initialize(channel:, address:, reason:, source_message: nil, notes: nil, audit: false)
      @channel = channel.to_s
      @address = Suppression.normalize_address(@channel, address)
      @reason = reason.to_s
      @source_message = source_message
      @notes = notes
      @audit = audit
    end

    def call
      raise ApplicationError::BusinessRule, "Endereço inválido para o canal" if @address.nil?

      transaction do
        suppression = find_or_create
        contacts = matching_contacts
        contacts.each do |contact|
          next if contact.consents.find_by(channel: @channel)&.status == "opted_out"

          RecordConsent.call(contact: contact, channel: @channel, status: "opted_out", source: SOURCES.fetch(@reason))
        end
        interrupt(contacts)
        suppression
      end
    end

    private

    def find_or_create
      existing = find_existing
      return existing if existing

      # Savepoint: se outro processo gravou o mesmo endereço agora, só esta parte é desfeita.
      suppression = Suppression.transaction(requires_new: true) do
        Suppression.create!(channel: @channel, address: @address, reason: @reason, notes: @notes,
          source_message_id: @source_message&.id, created_by: Current.user)
      end
      if @audit
        AuditLog.record!("suppression.created", auditable: suppression,
          metadata: { "channel" => @channel, "address" => @address, "reason" => @reason })
      end
      suppression
    rescue ActiveRecord::RecordNotUnique
      find_existing || raise
    end

    # Pelo endereço ou pelo resumo: o endereço já anonimizado continua contando como suprimido.
    def find_existing
      digest = Privacy::AddressDigest.call(ActsAsTenant.current_tenant&.id, @channel, @address)
      scope = Suppression.where(channel: @channel)
      scope.find_by(address: @address) || (digest && scope.find_by(address_digest: digest))
    end

    def matching_contacts
      @channel == "email" ? Contact.where(email: @address).to_a : Contact.where(phone_e164: @address).to_a
    end

    def interrupt(contacts)
      Cadences::Interrupt.for_contacts(contacts, reason: @reason == "bounced" ? "bounced" : "opted_out")
    end
  end
end
