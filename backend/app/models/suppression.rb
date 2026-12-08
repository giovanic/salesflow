# Endereço que não recebe mais nada no canal (descadastro, bounce, reclamação, pedido manual, "SAIR" no
# WhatsApp). Vale pelo endereço normalizado dentro da organização, inclusive para contatos criados depois.
class Suppression < ApplicationRecord
  CHANNELS = ContactConsent::CHANNELS
  REASONS = %w[unsubscribed bounced complained manual whatsapp_opt_out].freeze

  acts_as_tenant :organization

  belongs_to :created_by, class_name: "User", optional: true

  validates :channel, inclusion: { in: CHANNELS }
  validates :reason, inclusion: { in: REASONS }
  validates :address, presence: true, uniqueness: { scope: %i[organization_id channel] }
  validates :notes, length: { maximum: 500 }

  scope :search, ->(term) { where("suppressions.address ILIKE ?", "%#{sanitize_sql_like(term.to_s.strip.downcase)}%") }

  # E-mail em minúsculas; WhatsApp e telefone em E.164. Nil quando o endereço não é válido para o canal.
  def self.normalize_address(channel, raw)
    case channel
    when "email" then raw.to_s.strip.downcase.presence&.then { |email| email if email.match?(URI::MailTo::EMAIL_REGEXP) }
    when "whatsapp", "phone" then Privacy::Phone.e164(raw)
    end
  end

  def self.suppressed?(channel, address)
    address.present? && exists?(channel: channel, address: address)
  end
end
