# Reunião que o SDR (`booked_by`) marca para um executivo de contas (`assigned_to`) com um lead.
# Ciclo: agendada → realizada, não compareceu ou cancelada. Uma agendada por lead de cada vez.
class Meeting < ApplicationRecord
  STATUSES = %w[scheduled held no_show canceled].freeze
  CONCLUDED = %w[held no_show].freeze

  acts_as_tenant :organization

  belongs_to :lead
  belongs_to :booked_by, class_name: "User", optional: true
  belongs_to :assigned_to, class_name: "User", optional: true
  belongs_to :created_by, class_name: "User", optional: true

  normalizes :location, :outcome, :canceled_reason, with: CrmNormalization::TEXT
  normalizes :notes, with: ->(text) { text.to_s.strip.presence }

  validates :status, inclusion: { in: STATUSES }
  validates :scheduled_at, presence: true
  validates :assigned_to, presence: true, on: :create
  validates :duration_minutes, numericality: { only_integer: true, in: 5..480 }
  validates :location, length: { maximum: 500 }
  validates :outcome, :canceled_reason, length: { maximum: 160 }
  validates :notes, length: { maximum: 10_000 }
  validates :canceled_reason, presence: true, if: :canceled?
  validate :assigned_to_is_active_member, if: -> { assigned_to_id.present? && will_save_change_to_assigned_to_id? }
  validate :booked_by_is_active_member, if: -> { booked_by_id.present? && will_save_change_to_booked_by_id? }
  validate :lead_in_same_organization
  validate :single_scheduled_per_lead, if: :scheduled?
  validate :concluded_after_start, if: -> { will_save_change_to_status? && CONCLUDED.include?(status) }
  validate :no_return_to_scheduled, if: -> { persisted? && will_save_change_to_status? && scheduled? }

  before_save { self.status_changed_at = Time.current if new_record? || will_save_change_to_status? }
  # Reunião marcada para o lead para a cadência dele (quando a cadência pede: stop_on_meeting).
  after_create { Cadences::Interrupt.for_lead(lead, reason: "meeting_booked") }

  scope :chronological, -> { order(:scheduled_at, :id) }

  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  def ends_at = scheduled_at && scheduled_at + duration_minutes.minutes

  private

  def assigned_to_is_active_member
    return if Membership.active.exists?(user_id: assigned_to_id)

    errors.add(:assigned_to, "precisa ser um membro ativo da organização")
  end

  def booked_by_is_active_member
    return if Membership.active.exists?(user_id: booked_by_id)

    errors.add(:booked_by, "precisa ser um membro ativo da organização")
  end

  def lead_in_same_organization
    errors.add(:lead, "não pertence a esta organização") if lead && lead.organization_id != organization_id
  end

  def single_scheduled_per_lead
    others = Meeting.where(lead_id: lead_id, status: "scheduled").where.not(id: id)
    errors.add(:lead, "já tem uma reunião agendada") if others.exists?
  end

  def concluded_after_start
    errors.add(:status, "só pode ser registrada depois do horário da reunião") if scheduled_at.nil? || scheduled_at > Time.current
  end

  def no_return_to_scheduled
    errors.add(:status, "de uma reunião concluída ou cancelada não volta a agendada")
  end
end
