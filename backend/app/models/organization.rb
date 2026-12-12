class Organization < ApplicationRecord
  STATUSES = %w[active suspended].freeze
  SEGMENTS = %w[software servicos industria varejo saude educacao financeiro agencia consultoria outro].freeze
  COMPANY_SIZES = %w[1-10 11-50 51-200 201-500 500+].freeze

  # Ordem importa: membros e convites saem antes das funções que eles referenciam.
  has_many :memberships, dependent: :destroy
  has_many :invitations, dependent: :destroy
  has_many :roles, dependent: :destroy
  has_many :audit_logs, dependent: :destroy
  belongs_to :default_team, class_name: "Team", optional: true
  has_one_attached :logo

  enum :status, STATUSES.index_by(&:itself), default: "active", validate: true

  normalizes :name, with: ->(name) { name.squish }
  normalizes :document, with: ->(doc) { doc.gsub(/\D/, "").presence }

  validates :name, presence: true, length: { in: 2..120 }
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/ }
  validates :segment, inclusion: { in: SEGMENTS }, allow_nil: true
  validates :company_size, inclusion: { in: COMPANY_SIZES }, allow_nil: true
  validates :document, length: { is: 14, message: "deve ser um CNPJ com 14 dígitos" }, allow_nil: true
  validates :timezone, inclusion: { in: TZInfo::Timezone.all_identifiers }

  before_validation :assign_slug, on: :create

  def onboarding_completed? = onboarding_completed_at.present?

  def plan_details = Plan.fetch(plan)

  # Leads sem responsável podem ser distribuídos pelo rodízio da equipe padrão.
  # Funciona também fora do tenant (o serializer da organização aparece na lista de organizações do usuário).
  def auto_assign_available?
    return false unless default_team_id

    ActsAsTenant.without_tenant { Team.exists?(id: default_team_id, organization_id: id, auto_assign: true) }
  end

  private

  def assign_slug
    return if slug.present? || name.blank?

    base = name.parameterize.presence || "organizacao"
    candidate = base
    candidate = "#{base}-#{SecureRandom.alphanumeric(5).downcase}" while Organization.exists?(slug: candidate)
    self.slug = candidate
  end
end
