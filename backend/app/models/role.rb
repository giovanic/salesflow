class Role < ApplicationRecord
  acts_as_tenant :organization

  has_many :memberships, dependent: :restrict_with_error
  has_many :invitations, dependent: :destroy

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, length: { maximum: 60 }
  validates :key, presence: true, length: { maximum: 60 }, format: { with: /\A[a-z0-9_]+\z/ }
  validates_uniqueness_to_tenant :key
  validate :permissions_must_exist
  validate :system_role_key_is_immutable, on: :update

  before_validation :assign_key, on: :create
  before_destroy :prevent_system_role_destruction, prepend: true

  scope :ordered, -> { order(system: :desc, created_at: :asc) }

  def owner? = key == Permissions::OWNER_ROLE_KEY

  # O proprietário recebe automaticamente permissões novas do catálogo.
  def permission_set
    owner? ? Permissions::ALL : permissions
  end

  def grants?(permission) = permission_set.include?(permission)

  private

  def assign_key
    return if key.present? || name.blank?

    base = name.parameterize(separator: "_").tr("-", "_").squeeze("_").presence || "funcao"
    candidate = base
    candidate = "#{base}_#{SecureRandom.alphanumeric(4).downcase}" while Role.exists?(key: candidate)
    self.key = candidate
  end

  def permissions_must_exist
    unknown = Array(permissions) - Permissions::ALL
    errors.add(:permissions, "contém permissões desconhecidas: #{unknown.join(', ')}") if unknown.any?
  end

  def system_role_key_is_immutable
    errors.add(:key, "não pode ser alterada em funções do sistema") if system? && key_changed?
  end

  def prevent_system_role_destruction
    return unless system?

    errors.add(:base, "Funções do sistema não podem ser excluídas")
    throw :abort
  end
end
