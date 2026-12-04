# Exportação CSV gerada em segundo plano (DataExportJob). Só quem pediu baixa, até `expires_at`.
class DataExport < ApplicationRecord
  RESOURCES = %w[companies contacts leads].freeze
  STATUSES = %w[queued processing completed failed].freeze
  TTL = 24.hours

  acts_as_tenant :organization

  belongs_to :user, optional: true
  has_one_attached :file

  enum :status, STATUSES.index_by(&:itself), default: "queued", validate: true

  validates :resource, inclusion: { in: RESOURCES }

  scope :recent, -> { order(created_at: :desc) }

  def expired? = expires_at.present? && expires_at <= Time.current
  def downloadable? = completed? && file.attached? && !expired?

  def filename = "#{resource}-#{created_at.strftime('%Y%m%d-%H%M')}.csv"
end
