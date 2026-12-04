# Aceita só endereços http(s) com host. Evita `javascript:` e similares em campos exibidos como link.
class HttpUrlValidator < ActiveModel::EachValidator
  MESSAGE = "deve ser um endereço http(s) válido".freeze

  def validate_each(record, attribute, value)
    return if value.blank?

    uri = URI.parse(value)
    record.errors.add(attribute, MESSAGE) unless %w[http https].include?(uri.scheme) && uri.host.present?
  rescue URI::InvalidURIError
    record.errors.add(attribute, MESSAGE)
  end
end
