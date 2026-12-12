# Solicitação de um titular de dados (LGPD art. 18), registrada pelo encarregado da organização. O sistema dá o
# prazo, localiza os contatos e executa a ação; a resposta ao titular sai pelo canal em que ele pediu.
class PrivacyRequest < ApplicationRecord
  KINDS = %w[access information correction deletion opposition].freeze
  STATUSES = %w[open in_progress completed rejected].freeze
  PENDING = %w[open in_progress].freeze
  CHANNELS = %w[email phone form other].freeze
  # Art. 19, II: até 15 dias da data do pedido.
  DEADLINE = 15.days
  REPORT_TTL = 7.days

  acts_as_tenant :organization

  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :completed_by, class_name: "User", optional: true
  belongs_to :identity_verified_by, class_name: "User", optional: true
  has_one_attached :report_html
  has_one_attached :report_json

  normalizes :subject_name, with: CrmNormalization::TEXT
  normalizes :subject_email, with: ->(email) { email.to_s.strip.downcase.presence }
  normalizes :subject_phone, with: CrmNormalization::PHONE
  normalizes :notes, :response, :rejection_reason, with: ->(text) { text.to_s.strip.presence }

  before_validation { self.received_at ||= Time.current }
  before_validation :set_due_on

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :received_via, inclusion: { in: CHANNELS }
  validates :subject_name, presence: true, length: { maximum: 160 }
  validates :subject_email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }, allow_nil: true
  validates :subject_phone, length: { maximum: 40 }
  validates :notes, :response, length: { maximum: 10_000 }
  validates :rejection_reason, length: { maximum: 1000 }
  validates :rejection_reason, presence: true, if: :rejected?
  validate :email_or_phone_present
  validate :received_in_the_past, if: :will_save_change_to_received_at?

  scope :pending, -> { where(status: PENDING) }
  scope :overdue, -> { pending.where(due_on: ...today) }

  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  # Hoje no fuso da organização ativa.
  def self.today = Time.current.in_time_zone(ActsAsTenant.current_tenant&.timezone || Time.zone).to_date

  def pending? = PENDING.include?(status)
  def overdue? = pending? && due_on < self.class.today
  def identity_verified? = identity_verified_at.present?

  def report_available?
    report_html.attached? && report_expires_at.present? && report_expires_at.future?
  end

  def purge_report!
    report_html.purge
    report_json.purge
    update_columns(report_expires_at: nil)
  end

  private

  def set_due_on
    return unless received_at && organization

    self.due_on = received_at.in_time_zone(organization.timezone).to_date + DEADLINE
  end

  def email_or_phone_present
    errors.add(:base, "Informe o e-mail ou o telefone do titular") if subject_email.blank? && subject_phone.blank?
  end

  def received_in_the_past
    errors.add(:received_at, "não pode estar no futuro") if received_at && received_at > 5.minutes.from_now
  end
end
