module Privacy
  # Pode-se falar com o contato neste canal? Verificado ao enfileirar e de novo antes de entregar.
  #   e-mail: endereço, sem opted_out, fora da supressão (qualquer base legal);
  #   WhatsApp: telefone válido, fora da supressão e consentimento opted_in (política da Meta);
  #   ligação: telefone, sem opted_out, fora da supressão.
  module Eligibility
    Verdict = Data.define(:ok, :reason, :address)

    def self.check(contact:, channel:)
      address = address_for(contact, channel)
      return Verdict.new(ok: false, reason: "no_address", address: nil) if address.nil?

      consent = contact.consents.find_by(channel: channel)&.status
      return Verdict.new(ok: false, reason: "opted_out", address: address) if consent == "opted_out"
      return Verdict.new(ok: false, reason: "suppressed", address: address) if Suppression.suppressed?(channel, address)
      if channel == "whatsapp" && consent != "opted_in"
        return Verdict.new(ok: false, reason: "no_consent", address: address)
      end

      Verdict.new(ok: true, reason: nil, address: address)
    end

    def self.address_for(contact, channel)
      return if contact.nil?

      raw = channel == "email" ? contact.email : contact.phone
      Suppression.normalize_address(channel, raw)
    end
  end
end
