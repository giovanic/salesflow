# Aplica uma cadência a um conjunto de leads (inscrições). Ciclo: rascunho → em andamento ⇄ pausada → encerrada.
# O motor só executa passos de campanhas em andamento.
class Campaign < ApplicationRecord
  STATUSES = %w[draft running paused finished].freeze

  acts_as_tenant :organization

  belongs_to :cadence
  belongs_to :owner, class_name: "User", optional: true
  belongs_to :created_by, class_name: "User", optional: true
  has_many :enrollments, class_name: "CadenceEnrollment", dependent: :delete_all, inverse_of: :campaign

  normalizes :name, with: CrmNormalization::TEXT
  normalizes :description, with: ->(text) { text.to_s.strip.presence }

  validates :name, presence: true, length: { maximum: 120 }
  validates :description, length: { maximum: 2000 }
  validates :status, inclusion: { in: STATUSES }
  validate :cadence_in_same_organization

  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  private

  def cadence_in_same_organization
    errors.add(:cadence, "não pertence a esta organização") if cadence && cadence.organization_id != organization_id
  end
end
