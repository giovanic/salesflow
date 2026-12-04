class Company < ApplicationRecord
  include TracksHistory
  include Taggable

  SIZES = Organization::COMPANY_SIZES

  acts_as_tenant :organization

  belongs_to :created_by, class_name: "User", optional: true
  # Ordem importa: o bloqueio por leads é avaliado antes de desvincular contatos.
  has_many :leads, dependent: :restrict_with_error
  has_many :contacts, dependent: :nullify
  has_many :activities

  tracks_history :name, :legal_name, :document, :domain, :website, :phone, :segment, :size,
    :city, :state, :linkedin_url, :description, :source

  normalizes :name, :legal_name, :segment, :city, :source, with: CrmNormalization::TEXT
  normalizes :document, with: CrmNormalization::DIGITS
  normalizes :phone, with: CrmNormalization::PHONE
  normalizes :website, :linkedin_url, with: CrmNormalization::URL
  normalizes :domain, with: CrmNormalization::DOMAIN
  normalizes :state, with: ->(state) { state.to_s.strip.upcase.presence }
  normalizes :description, with: ->(text) { text.to_s.strip.presence }

  validates :name, presence: true, length: { maximum: 160 }
  validates :legal_name, :segment, :city, :source, length: { maximum: 160 }
  validates :document, length: { is: 14, message: "deve ser um CNPJ com 14 dígitos" }, allow_nil: true
  validates_uniqueness_to_tenant :document, allow_nil: true, message: "já está cadastrado em outra empresa"
  validates :domain, format: { with: CrmNormalization::DOMAIN_FORMAT }, length: { maximum: 253 }, allow_nil: true
  validates :website, :linkedin_url, http_url: true, length: { maximum: 500 }
  validates :phone, length: { maximum: 40 }
  validates :size, inclusion: { in: SIZES }, allow_nil: true
  validates :state, inclusion: { in: CrmNormalization::STATES, message: "deve ser uma UF válida" }, allow_nil: true
  validates :description, length: { maximum: 10_000 }

  before_validation :derive_domain_from_website

  # Atividades só da empresa somem com ela; as que também pertencem a contato ou lead perdem só o vínculo.
  before_destroy :detach_activities, prepend: false

  scope :search, ->(term) {
    pattern = "%#{sanitize_sql_like(term.to_s.squish)}%"
    digits = term.to_s.gsub(/\D/, "")
    where("companies.name ILIKE :p OR companies.domain ILIKE :p OR companies.legal_name ILIKE :p", p: pattern)
      .or(digits.length >= 4 ? where("companies.document LIKE ?", "%#{digits}%") : none)
  }

  private

  def derive_domain_from_website
    self.domain = website if domain.blank? && website.present?
  end

  def detach_activities
    Activity.where(company_id: id, contact_id: nil, lead_id: nil).delete_all
    Activity.where(company_id: id).update_all(company_id: nil)
  end
end
