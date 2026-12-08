module Privacy
  # Telefone em E.164 para casar supressões e mensagens de WhatsApp recebidas, qualquer que seja o formato
  # digitado. Sem "+", assume o país padrão (Brasil): 10 ou 11 dígitos depois de tirar zeros à esquerda
  # (DDD com ou sem 0) ou 12–13 dígitos começando por 55.
  module Phone
    def self.e164(raw, default_country: "55")
      text = raw.to_s.strip
      digits = text.gsub(/\D/, "")
      return if digits.empty?
      return ("+#{digits}" if digits.length.between?(10, 15)) if text.start_with?("+")

      national = digits.sub(/\A0+/, "")
      return "+#{default_country}#{national}" if national.length.between?(10, 11)
      return "+#{digits}" if digits.start_with?(default_country) && digits.length.between?(12, 13)

      nil
    end

    # Formas do mesmo celular brasileiro: a Meta costuma mandar o `wa_id` sem o nono dígito
    # (+55 11 8888-7777 para +55 11 98888-7777). Para outros números, só o próprio.
    def self.variants(e164)
      return [] if e164.blank?

      match = e164.match(/\A\+55(\d{2})(\d+)\z/)
      return [ e164 ] unless match

      area, number = match.captures
      if number.length == 8 && number.start_with?(/[6-9]/) then [ e164, "+55#{area}9#{number}" ]
      elsif number.length == 9 && number.start_with?("9") then [ e164, "+55#{area}#{number[1..]}" ]
      else [ e164 ]
      end
    end
  end
end
