# Mensagem enviada ou recebida. As enviadas formam o outbox: nascem "queued" na transação de quem as
# pediu e o DeliverMessageJob (com a varredura como rede de segurança) as entrega uma única vez.
class Message < ApplicationRecord
  STATUSES = %w[queued sending sent delivered read failed bounced canceled received].freeze
  # Ordem dos status de entrega: um evento atrasado nunca rebaixa a mensagem (lida não volta a entregue).
  STATUS_RANK = { "queued" => 0, "sending" => 1, "sent" => 2, "delivered" => 3, "read" => 4 }.freeze

  acts_as_tenant :organization

  belongs_to :conversation
  belongs_to :contact
  belongs_to :lead, optional: true
  belongs_to :channel_account, optional: true
  belongs_to :sent_by, class_name: "User", optional: true

  validates :direction, inclusion: { in: %w[outbound inbound] }
  validates :channel, inclusion: { in: ChannelAccount::CHANNELS }
  validates :status, inclusion: { in: STATUSES }
  validates :subject, length: { maximum: 250 }
  validates :body, length: { maximum: 50_000 }

  after_create_commit :enqueue_delivery, if: -> { outbound? && queued? }

  scope :outbound, -> { where(direction: "outbound") }
  scope :inbound, -> { where(direction: "inbound") }
  scope :chronological, -> { order(:created_at, :id) }

  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }
  def outbound? = direction == "outbound"
  def inbound? = direction == "inbound"

  private

  def enqueue_delivery = DeliverMessageJob.perform_later(organization_id, id)
end
