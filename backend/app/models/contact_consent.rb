# Consentimento de um contato por canal: opted_in (aceitou receber) ou opted_out (pediu para não receber),
# com a origem e quem registrou. Sem registro, vale a base legal do contato (e-mail e ligação liberados;
# WhatsApp exige opted_in).
class ContactConsent < ApplicationRecord
  CHANNELS = %w[email whatsapp phone].freeze
  STATUSES = %w[opted_in opted_out].freeze

  acts_as_tenant :organization

  belongs_to :contact
  belongs_to :recorded_by, class_name: "User", optional: true

  normalizes :source, with: CrmNormalization::TEXT

  validates :channel, inclusion: { in: CHANNELS }
  validates :status, inclusion: { in: STATUSES }
  validates :source, presence: true, length: { maximum: 160 }
  validates :channel, uniqueness: { scope: :contact_id }
end
