# Pedido ao AI Copilot: um recurso (resumo, próxima ação…) sobre um registro, feito por uma pessoa.
# A IA só sugere: o pedido guarda o resultado validado, o consumo e o feedback, e nunca muda o CRM.
class AiRequest < ApplicationRecord
  FEATURES = %w[lead_summary next_action qualification conversation_analysis reply_draft cadence_step_draft
                meeting_prep team_insights].freeze
  STATUSES = %w[pending running succeeded failed refused].freeze
  OPEN_STATUSES = %w[pending running].freeze
  FEEDBACKS = %w[useful not_useful].freeze
  MICROS_PER_CREDIT = 10_000

  acts_as_tenant :organization

  belongs_to :user, optional: true
  belongs_to :lead, optional: true
  belongs_to :conversation, optional: true
  belongs_to :meeting, optional: true
  belongs_to :cadence, optional: true
  belongs_to :reused_from, class_name: "AiRequest", optional: true

  validates :feature, inclusion: { in: FEATURES }
  validates :status, inclusion: { in: STATUSES }
  validates :feedback, inclusion: { in: FEEDBACKS }, allow_nil: true
  validates :feedback_comment, length: { maximum: 1000 }
  validates :provider, :model, presence: true

  scope :open, -> { where(status: OPEN_STATUSES) }
  scope :charged, -> { where(reused_from_id: nil) }
  scope :in_month, lambda { |organization, month|
    zone = ActiveSupport::TimeZone[organization.timezone]
    start = zone.local(month.year, month.month, 1)
    where(created_at: start...start.next_month)
  }

  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  def open? = OPEN_STATUSES.include?(status)
  def reused? = reused_from_id.present?
  def credits = (cost_micros / MICROS_PER_CREDIT.to_f).round(2)
end
