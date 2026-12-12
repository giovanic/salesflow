# Lead: a prospecção de uma pessoa (contato) e/ou empresa que percorre o pipeline,
# com um responsável (SDR). Quem tem só `leads.read` enxerga apenas os leads de que é responsável.
class Lead < ApplicationRecord
  include TracksHistory
  include Taggable

  acts_as_tenant :organization

  belongs_to :contact, optional: true
  belongs_to :company, optional: true
  belongs_to :pipeline_stage
  belongs_to :owner, class_name: "User", optional: true
  belongs_to :created_by, class_name: "User", optional: true
  has_many :activities, dependent: :delete_all
  has_many :meetings, dependent: :delete_all
  # Conversas e mensagens são do contato: sobrevivem ao lead.
  has_many :conversations, dependent: :nullify
  has_many :messages, dependent: :nullify
  # Inscrições e passos saem junto com o lead (FK em cascata no banco).
  has_many :cadence_enrollments, dependent: nil

  # Como o responsável foi definido nesta gravação: "auto_assign" (rodízio) ou "bulk_assign" (lote).
  # Vai para os metadados do histórico; sem valor, a troca de responsável é "manual".
  attr_accessor :assignment_via

  # Etapa e responsável têm eventos próprios (stage_changed, owner_changed).
  tracks_history :source, :estimated_value, :notes, :contact_id, :company_id

  normalizes :source, :lost_reason, with: CrmNormalization::TEXT
  normalizes :notes, with: ->(text) { text.to_s.strip.presence }

  validates :source, :lost_reason, length: { maximum: 160 }
  validates :notes, length: { maximum: 10_000 }
  validates :estimated_value, numericality: { greater_than_or_equal_to: 0, less_than: 10**12 }, allow_nil: true
  validate :contact_or_company_present
  validate :references_in_same_organization
  validate :owner_is_active_member, if: -> { owner_id.present? && will_save_change_to_owner_id? }
  validate :lost_reason_when_lost, if: :will_save_change_to_pipeline_stage_id?
  validate :single_open_lead_per_contact
  validate :contact_not_anonymized, if: :will_save_change_to_contact_id?

  before_validation :assign_defaults
  after_update :record_stage_change, if: :saved_change_to_pipeline_stage_id?
  after_update :record_owner_change, if: :saved_change_to_owner_id?
  after_update :stop_cadence, if: -> { saved_change_to_pipeline_stage_id? && pipeline_stage.kind.in?(%w[won lost]) }

  scope :search, ->(term) {
    pattern = "%#{sanitize_sql_like(term.to_s.squish)}%"
    left_joins(:contact, :company)
      .where("contacts.name ILIKE :p OR contacts.email ILIKE :p OR companies.name ILIKE :p", p: pattern)
  }
  scope :with_status, ->(kind) { joins(:pipeline_stage).where(pipeline_stages: { kind: kind }) }

  def display_name
    [ contact&.name, company&.name ].compact.join(" · ")
  end

  def status = pipeline_stage&.kind

  # Metadados lidos pelos indicadores (Analytics): o dono depois do evento e, na etapa, o tipo de destino.
  def history_metadata_for(action)
    case action
    when "created" then { "owner_id" => owner_id, "via" => assignment_via }.reject { |key, value| key == "via" && value.nil? }
    when "owner_changed" then { "owner_id" => owner_id, "via" => assignment_via || "manual" }
    when "stage_changed" then { "to_kind" => pipeline_stage.kind, "owner_id" => owner_id }
    else {}
    end
  end

  private

  def assign_defaults
    self.pipeline_stage ||= PipelineStage.entry
    self.company ||= contact&.company
    self.stage_changed_at = Time.current if new_record? || will_save_change_to_pipeline_stage_id?
    self.lost_reason = nil if pipeline_stage && !pipeline_stage.lost?
  end

  def contact_or_company_present
    errors.add(:base, "Informe o contato ou a empresa do lead") if contact.nil? && company.nil?
  end

  def references_in_same_organization
    { contact: contact, company: company, pipeline_stage: pipeline_stage }.each do |name, record|
      errors.add(name, "não pertence a esta organização") if record && record.organization_id != organization_id
    end
  end

  def owner_is_active_member
    return if Membership.active.exists?(user_id: owner_id)

    errors.add(:owner, "precisa ser um membro ativo da organização")
  end

  def lost_reason_when_lost
    errors.add(:lost_reason, "é obrigatório ao desqualificar o lead") if pipeline_stage&.lost? && lost_reason.blank?
  end

  def single_open_lead_per_contact
    return if contact_id.nil? || !pipeline_stage&.open?

    others = Lead.with_status("open").where(contact_id: contact_id).where.not(id: id)
    errors.add(:contact, "já tem um lead em andamento") if others.exists?
  end

  def contact_not_anonymized
    errors.add(:contact, "foi anonimizado a pedido do titular") if contact&.anonymized?
  end

  def record_stage_change
    before = PipelineStage.find_by(id: pipeline_stage_id_before_last_save)
    changeset = { "stage" => [ before&.name, pipeline_stage.name ] }
    changeset["lost_reason"] = lost_reason if lost_reason
    record_history!("stage_changed", changeset, metadata: history_metadata_for("stage_changed"))
  end

  # Convertido ou descartado por qualquer caminho (ficha, quadro, importação): a cadência para.
  def stop_cadence = Cadences::Interrupt.for_lead(self, reason: "lead_closed")

  def record_owner_change
    before = User.find_by(id: owner_id_before_last_save)
    record_history!("owner_changed", { "owner" => [ before&.name, owner&.name ] },
      metadata: history_metadata_for("owner_changed"))
  end
end
