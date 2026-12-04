# Etapa do pipeline de leads (um pipeline por organização). `kind` diz se a etapa é de
# trabalho em andamento (open), de sucesso (won: oportunidade entregue) ou de descarte (lost).
class PipelineStage < ApplicationRecord
  KINDS = %w[open won lost].freeze
  COLORS = Tag::COLORS

  DEFAULTS = [
    { name: "Novo", kind: "open", color: "slate" },
    { name: "Atribuído", kind: "open", color: "sky" },
    { name: "Em contato", kind: "open", color: "indigo" },
    { name: "Qualificado", kind: "open", color: "violet" },
    { name: "Reunião agendada", kind: "open", color: "amber" },
    { name: "Oportunidade", kind: "won", color: "emerald" },
    { name: "Desqualificado", kind: "lost", color: "rose" }
  ].freeze

  acts_as_tenant :organization

  has_many :leads, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, length: { maximum: 40 }
  validates :kind, inclusion: { in: KINDS }
  validates :color, inclusion: { in: COLORS }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :name_unique_in_organization

  scope :ordered, -> { order(:position, :created_at) }

  def self.create_defaults!
    DEFAULTS.each_with_index { |attributes, position| create!(**attributes, position: position) }
  end

  # Etapa de entrada dos leads novos: a primeira etapa aberta.
  def self.entry = ordered.find_by(kind: "open")

  def open? = kind == "open"
  def lost? = kind == "lost"

  private

  def name_unique_in_organization
    return if name.blank?

    duplicate = PipelineStage.where("lower(name) = ?", name.downcase).where.not(id: id).exists?
    errors.add(:name, "já existe no pipeline") if duplicate
  end
end
