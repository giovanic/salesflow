# Atividade registrada por uma pessoa (nota, ligação, e-mail, reunião, WhatsApp) ou tarefa a fazer.
# Ligada a um lead, contato ou empresa; os vínculos mais amplos são preenchidos a partir do mais
# específico (lead → contato e empresa), para que a atividade apareça em todas as linhas do tempo.
class Activity < ApplicationRecord
  KINDS = %w[note call email meeting whatsapp task].freeze

  acts_as_tenant :organization

  belongs_to :lead, optional: true
  belongs_to :contact, optional: true
  belongs_to :company, optional: true
  belongs_to :user, optional: true
  # Tarefa criada por um passo de cadência (referência solta: a tarefa sobrevive à inscrição).
  belongs_to :cadence_step_run, optional: true

  normalizes :subject, :outcome, with: CrmNormalization::TEXT
  normalizes :body, with: ->(text) { text.to_s.strip.presence }

  validates :kind, inclusion: { in: KINDS }
  validates :subject, presence: true, length: { maximum: 160 }
  validates :outcome, length: { maximum: 80 }
  validates :body, length: { maximum: 10_000 }
  validates :due_at, presence: true, if: :task?
  validate :subject_present
  validate :references_in_same_organization

  before_validation :fill_references
  before_validation { self.occurred_at ||= (task? && due_at) || Time.current }
  after_save :touch_lead_activity, if: :done?
  # Tarefa de um passo de ligação/tarefa concluída: a cadência segue a partir de agora.
  after_update :resume_cadence, if: -> { cadence_step_run_id && saved_change_to_completed_at? && completed_at }

  scope :timeline, -> { order(occurred_at: :desc, created_at: :desc) }
  scope :open_tasks, -> { where(kind: "task", completed_at: nil) }

  def task? = kind == "task"
  def done? = !task? || completed_at.present?

  # O registro mais específico ao qual a atividade pertence (define quem pode editá-la).
  def target = lead || contact || company

  private

  def fill_references
    if lead
      self.contact ||= lead.contact
      self.company ||= lead.company
    end
    self.company ||= contact&.company
  end

  def subject_present
    errors.add(:base, "Informe o lead, o contato ou a empresa da atividade") if target.nil?
  end

  def references_in_same_organization
    { lead: lead, contact: contact, company: company }.each do |name, record|
      errors.add(name, "não pertence a esta organização") if record && record.organization_id != organization_id
    end
  end

  def resume_cadence = Cadences::ResumeAfterTask.call(activity: self)

  def touch_lead_activity
    return unless lead
    return if lead.last_activity_at && lead.last_activity_at >= occurred_at

    lead.update_column(:last_activity_at, occurred_at)
  end
end
