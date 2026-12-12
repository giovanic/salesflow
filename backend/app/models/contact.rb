class Contact < ApplicationRecord
  include TracksHistory
  include Taggable

  # LGPD art. 7º — bases legais aplicáveis à prospecção B2B.
  LEGAL_BASES = %w[legitimate_interest consent contract legal_obligation].freeze

  acts_as_tenant :organization

  belongs_to :company, optional: true
  belongs_to :created_by, class_name: "User", optional: true
  has_many :leads, dependent: :restrict_with_error
  has_many :activities
  has_many :consents, class_name: "ContactConsent", dependent: :delete_all
  has_many :cadence_enrollments, dependent: :nullify

  tracks_history :name, :email, :phone, :job_title, :linkedin_url, :notes, :source, :legal_basis, :company_id

  normalizes :name, :job_title, :source, with: CrmNormalization::TEXT
  normalizes :email, with: ->(email) { email.to_s.strip.downcase.presence }
  normalizes :phone, with: CrmNormalization::PHONE
  normalizes :linkedin_url, with: CrmNormalization::URL
  normalizes :notes, with: ->(text) { text.to_s.strip.presence }

  validates :name, presence: true, length: { maximum: 160 }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }, allow_nil: true
  validates_uniqueness_to_tenant :email, allow_nil: true, message: "já está cadastrado em outro contato"
  validates :phone, length: { maximum: 40 }
  validates :job_title, :source, length: { maximum: 160 }
  validates :linkedin_url, http_url: true, length: { maximum: 500 }
  validates :notes, length: { maximum: 10_000 }
  validates :legal_basis, inclusion: { in: LEGAL_BASES, message: "deve ser uma base legal válida" }
  validate :company_in_same_organization

  before_validation { self.phone_e164 = Privacy::Phone.e164(phone) }
  before_destroy :detach_activities, prepend: false

  scope :search, ->(term) {
    pattern = "%#{sanitize_sql_like(term.to_s.squish)}%"
    where("contacts.name ILIKE :p OR contacts.email ILIKE :p OR contacts.phone ILIKE :p", p: pattern)
  }

  # Titular anonimizado (LGPD): só leitura, fora de exportação, campanha e novos leads.
  scope :identified, -> { where(anonymized_at: nil) }

  def anonymized? = anonymized_at.present?

  def consent_for(channel) = consents.find { |consent| consent.channel == channel }

  private

  def company_in_same_organization
    return if company.nil? || company.organization_id == organization_id

    errors.add(:company, "não pertence a esta organização")
  end

  def detach_activities
    Activity.where(contact_id: id, lead_id: nil).delete_all
    Activity.where(contact_id: id).update_all(contact_id: nil)
  end
end
