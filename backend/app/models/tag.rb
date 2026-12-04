class Tag < ApplicationRecord
  COLORS = %w[slate sky indigo violet amber emerald rose orange teal pink].freeze

  acts_as_tenant :organization

  has_many :taggings, dependent: :delete_all

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, length: { maximum: 40 }
  validates :color, inclusion: { in: COLORS }
  validate :name_unique_in_organization

  scope :ordered, -> { order(:name) }

  # Corrida entre duas requisições criando a mesma tag: o índice único decide e a segunda reaproveita.
  def self.find_or_create_by_name!(name)
    by_name(name) || create!(name: name)
  rescue ActiveRecord::RecordNotUnique
    by_name(name) || raise
  end

  def self.by_name(name) = where("lower(name) = ?", name.to_s.squish.downcase).first

  private

  def name_unique_in_organization
    return if name.blank?

    duplicate = Tag.where("lower(name) = ?", name.downcase).where.not(id: id).exists?
    errors.add(:name, "já existe") if duplicate
  end
end
