# Sequência reutilizável de passos (e-mail, WhatsApp, ligação, tarefa) com esperas entre eles e uma
# janela de envio no fuso da organização. Campanhas aplicam a cadência a leads.
class Cadence < ApplicationRecord
  STATUSES = %w[draft active archived].freeze
  MAX_STEPS = 30

  acts_as_tenant :organization

  belongs_to :created_by, class_name: "User", optional: true
  has_many :steps, -> { order(:position) }, class_name: "CadenceStep", dependent: :delete_all, inverse_of: :cadence
  has_many :campaigns, dependent: :restrict_with_error

  normalizes :name, with: CrmNormalization::TEXT
  normalizes :description, with: ->(text) { text.to_s.strip.presence }

  validates :name, presence: true, length: { maximum: 120 }
  validates :description, length: { maximum: 2000 }
  validates :status, inclusion: { in: STATUSES }
  validates :send_start_minute, numericality: { only_integer: true, in: 0..1439 }
  validates :send_end_minute, numericality: { only_integer: true, in: 1..1440 }
  validate :send_window_consistent

  # Usada por campanha iniciada: os passos não mudam (inscrições em andamento ficariam inconsistentes).
  def locked? = persisted? && campaigns.where.not(started_at: nil).exists?

  def window(timezone) = Cadences::SendWindow.new(self, timezone)

  private

  def send_window_consistent
    days = Array(send_days)
    errors.add(:send_days, "precisa ter ao menos um dia") if days.empty?
    errors.add(:send_days, "tem dia inválido") unless days.all? { |day| day.is_a?(Integer) && day.between?(0, 6) }
    return unless send_start_minute && send_end_minute && send_start_minute >= send_end_minute

    errors.add(:send_end_minute, "precisa ser depois do início")
  end
end
