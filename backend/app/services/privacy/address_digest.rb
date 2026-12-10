module Privacy
  # Resumo HMAC do endereço normalizado (por organização e canal). Permite continuar bloqueando o envio
  # depois que o endereço em claro foi apagado na anonimização.
  class AddressDigest < ApplicationService
    def initialize(organization_id, channel, raw)
      @organization_id = organization_id
      @channel = channel.to_s
      @raw = raw
    end

    def call
      address = Suppression.normalize_address(@channel, @raw)
      return if address.nil?

      key = Rails.application.key_generator.generate_key("suppression-digest:#{@organization_id}", 32)
      OpenSSL::HMAC.hexdigest("SHA256", key, "#{@channel}:#{address}")
    end
  end
end
