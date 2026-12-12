# Um lead percorrendo a cadência de uma campanha. `current_position` é o último passo executado;
# `next_run_at`, quando o motor executa o próximo (nulo enquanto espera uma tarefa ou antes de a campanha começar).
# Uma inscrição ativa ou pausada por lead (índice único parcial).
class CadenceEnrollment < ApplicationRecord
  STATUSES = %w[active paused completed stopped].freeze
  RUNNING = %w[active paused].freeze
  STOP_REASONS = %w[replied meeting_booked lead_closed opted_out bounced manual campaign_finished contact_missing privacy].freeze

  acts_as_tenant :organization

  belongs_to :campaign
  belongs_to :cadence
  belongs_to :lead
  belongs_to :contact, optional: true
  belongs_to :enrolled_by, class_name: "User", optional: true
  belongs_to :stopped_by, class_name: "User", optional: true
  has_many :step_runs, class_name: "CadenceStepRun", foreign_key: :enrollment_id, dependent: :delete_all,
    inverse_of: :enrollment

  validates :status, inclusion: { in: STATUSES }
  validates :stop_reason, inclusion: { in: STOP_REASONS }, allow_nil: true

  scope :running, -> { where(status: RUNNING) }

  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  def next_step = cadence.steps.find { |step| step.position > current_position }
end
