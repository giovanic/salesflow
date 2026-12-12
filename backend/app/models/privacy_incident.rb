# Incidente de segurança com dados pessoais, registrado pela organização (controladora). Risco relevante precisa ser
# comunicado à ANPD e aos titulares em 3 dias úteis; o de risco baixo fica só no registro, que é obrigatório.
class PrivacyIncident < ApplicationRecord
  CATEGORIES = %w[identification contact communications commercial credentials other].freeze
  RISK_LEVELS = %w[low relevant].freeze
  STATUSES = %w[open contained closed].freeze
  NOTIFICATION_BUSINESS_DAYS = 3

  acts_as_tenant :organization

  belongs_to :created_by, class_name: "User", optional: true

  normalizes :title, with: CrmNormalization::TEXT
  normalizes :description, :containment, with: ->(text) { text.to_s.strip.presence }
  normalizes :data_categories, with: ->(list) { Array(list).map(&:to_s).compact_blank.uniq }

  before_validation :set_notification_due_on
  before_validation { self.closed_at = closed? ? (closed_at || Time.current) : nil }

  validates :title, presence: true, length: { maximum: 160 }
  validates :detected_at, presence: true
  validates :description, presence: true, length: { maximum: 10_000 }
  validates :containment, length: { maximum: 10_000 }
  validates :risk_level, inclusion: { in: RISK_LEVELS }
  validates :status, inclusion: { in: STATUSES }
  validates :affected_subjects, numericality: { only_integer: true, in: 0..100_000_000 }, allow_nil: true
  validate :known_categories
  validate :dates_in_the_past

  def closed? = status == "closed"
  def relevant? = risk_level == "relevant"

  # Falta comunicar a ANPD ou os titulares.
  def notification_pending? = relevant? && (anpd_notified_at.nil? || subjects_notified_at.nil?)

  private

  def set_notification_due_on
    return unless detected_at && organization

    day = detected_at.in_time_zone(organization.timezone).to_date
    self.notification_due_on = Privacy::BusinessDays.add(day, NOTIFICATION_BUSINESS_DAYS)
  end

  def known_categories
    errors.add(:data_categories, "tem um tipo de dado desconhecido") if (data_categories - CATEGORIES).any?
  end

  def dates_in_the_past
    %i[detected_at occurred_at anpd_notified_at subjects_notified_at].each do |attribute|
      value = public_send(attribute)
      errors.add(attribute, "não pode estar no futuro") if value && will_save_change_to_attribute?(attribute) && value > 5.minutes.from_now
    end
  end
end
