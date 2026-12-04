class Membership < ApplicationRecord
  STATUSES = %w[active suspended].freeze

  acts_as_tenant :organization

  belongs_to :user
  belongs_to :role
  belongs_to :invited_by, class_name: "User", optional: true

  enum :status, STATUSES.index_by(&:itself), default: "active", validate: true

  validates_uniqueness_to_tenant :user_id, message: "já é membro desta organização"
  validate :role_belongs_to_organization

  delegate :permission_set, :owner?, to: :role

  scope :owners, -> { joins(:role).where(roles: { key: Permissions::OWNER_ROLE_KEY }) }

  def can?(permission) = active? && role.grants?(permission)

  private

  def role_belongs_to_organization
    return if role.nil? || role.organization_id == organization_id

    errors.add(:role, "não pertence a esta organização")
  end
end
