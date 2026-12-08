# Thread com um contato num canal e numa conta (caixa de e-mail ou número de WhatsApp). Aparece na caixa
# de entrada; a visibilidade é a do lead (ver ConversationPolicy).
class Conversation < ApplicationRecord
  STATUSES = %w[open closed].freeze
  WHATSAPP_WINDOW = 24.hours

  acts_as_tenant :organization

  belongs_to :contact
  belongs_to :lead, optional: true
  belongs_to :channel_account, optional: true
  has_many :messages, dependent: :delete_all

  validates :channel, inclusion: { in: ChannelAccount::CHANNELS }
  validates :status, inclusion: { in: STATUSES }

  # A empresa só manda texto livre no WhatsApp até 24 h depois da última mensagem do contato.
  def whatsapp_window_open?(now = Time.current)
    last_inbound_at.present? && last_inbound_at > now - WHATSAPP_WINDOW
  end
end
