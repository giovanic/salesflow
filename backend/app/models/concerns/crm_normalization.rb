# Normalização e validação comuns aos cadastros do CRM (texto, URLs, domínio, telefone).
module CrmNormalization
  STATES = %w[AC AL AP AM BA CE DF ES GO MA MT MS MG PA PB PR PE PI RJ RN RS RO RR SC SP SE TO].freeze

  TEXT = ->(value) { value.to_s.squish.presence }
  DIGITS = ->(value) { value.to_s.gsub(/\D/, "").presence }
  PHONE = ->(value) { value.to_s.gsub(/[^\d+()\- ]/, "").squish.presence }
  # Sem esquema, assume https. Esquemas que não sejam http(s) (ex.: javascript:) ficam como estão e
  # falham na validação: o valor é exibido como link na interface.
  URL = lambda do |value|
    value = value.to_s.strip
    next if value.empty?

    value.match?(%r{\A[a-z][a-z0-9+.-]*:}i) ? value : "https://#{value}"
  end
  # "https://www.Acme.com.br/contato" → "acme.com.br"
  DOMAIN = lambda do |value|
    value = value.to_s.strip.downcase.sub(%r{\A[a-z][a-z0-9+.-]*://}, "").sub(/\Awww\./, "")
    value.split(%r{[/?#:]}).first.presence
  end

  DOMAIN_FORMAT = /\A[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)+\z/
end
