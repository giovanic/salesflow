# Evento recebido de um provedor (webhook). Único pelo id externo na conta; processado uma vez.
class WebhookEvent < ApplicationRecord
  STATUSES = %w[pending processing processed failed ignored].freeze
  MAX_ATTEMPTS = 5

  acts_as_tenant :organization

  belongs_to :channel_account

  validates :status, inclusion: { in: STATUSES }
end
