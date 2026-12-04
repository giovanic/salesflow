# Importação de planilha (CSV/XLSX): upload → mapeamento de colunas → pré-visualização → execução
# em segundo plano (DataImportJob). O arquivo fica no Active Storage.
class DataImport < ApplicationRecord
  KINDS = %w[companies contacts leads].freeze
  STATUSES = %w[pending queued processing completed failed].freeze
  DUPLICATE_STRATEGIES = %w[skip update].freeze
  MAX_BYTES = 10.megabytes
  MAX_ROWS = 50_000
  MAX_ERRORS = 500

  acts_as_tenant :organization

  belongs_to :user, optional: true
  has_one_attached :file

  enum :status, STATUSES.index_by(&:itself), default: "pending", validate: true

  validates :kind, inclusion: { in: KINDS }
  validates :filename, presence: true, length: { maximum: 255 }

  scope :recent, -> { order(created_at: :desc) }

  def finished? = completed? || failed?

  def option(key) = options.to_h[key.to_s]
end
