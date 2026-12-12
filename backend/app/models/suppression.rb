# Endereço que não recebe mais nada no canal (descadastro, bounce, reclamação, pedido manual, "SAIR" no
# WhatsApp). Vale pelo endereço normalizado dentro da organização, inclusive para contatos criados depois.
class Suppression < ApplicationRecord
  CHANNELS = ContactConsent::CHANNELS
  REASONS = %w[unsubscribed bounced complained manual whatsapp_opt_out erasure].freeze

  acts_as_tenant :organization

  belongs_to :created_by, class_name: "User", optional: true

  validates :channel, inclusion: { in: CHANNELS }
  validates :reason, inclusion: { in: REASONS }
  validates :address, uniqueness: { scope: %i[organization_id channel] }, allow_nil: true
  validates :address_digest, uniqueness: { scope: %i[organization_id channel] }, allow_nil: true
  validate :address_or_digest_present

  before_validation :store_address_digest
  validates :notes, length: { maximum: 500 }

  scope :search, ->(term) { where("suppressions.address ILIKE ?", "%#{sanitize_sql_like(term.to_s.strip.downcase)}%") }

  # E-mail em minúsculas; WhatsApp e telefone em E.164. Nil quando o endereço não é válido para o canal.
  def self.normalize_address(channel, raw)
    case channel
    when "email" then raw.to_s.strip.downcase.presence&.then { |email| email if email.match?(URI::MailTo::EMAIL_REGEXP) }
    when "whatsapp", "phone" then Privacy::Phone.e164(raw)
    end
  end

  # Vale pelo endereço ou pelo resumo dele (supressão anonimizada não guarda o endereço).
  def self.suppressed?(channel, address)
    return false if address.blank?

    digest = Privacy::AddressDigest.call(ActsAsTenant.current_tenant&.id, channel, address)
    exists?(channel: channel, address: address) || (digest.present? && exists?(channel: channel, address_digest: digest))
  end

  def anonymized? = address.nil?

  private

  def store_address_digest
    return if address.blank?

    self.address_digest = Privacy::AddressDigest.call(organization_id, channel, address) || address_digest
  end

  def address_or_digest_present
    errors.add(:address, :blank) if address.blank? && address_digest.blank?
  end
end
