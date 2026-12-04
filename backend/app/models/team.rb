# Equipe de pré-vendas. Cada pessoa está em no máximo uma equipe da organização.
# `auto_assign` liga o rodízio quando a equipe é a padrão da organização (`default_team_id`).
class Team < ApplicationRecord
  acts_as_tenant :organization

  belongs_to :manager, class_name: "User", optional: true
  has_many :team_memberships, dependent: :delete_all
  has_many :goals, dependent: :delete_all
  has_many :members, through: :team_memberships, source: :user

  normalizes :name, with: ->(name) { name.squish }
  normalizes :description, with: ->(text) { text.to_s.strip.presence }

  validates :name, presence: true, length: { maximum: 60 }
  validates :description, length: { maximum: 500 }
  validate :name_unique_in_organization
  validate :manager_is_active_member, if: -> { manager_id.present? && will_save_change_to_manager_id? }

  def default? = organization&.default_team_id == id

  private

  def name_unique_in_organization
    return if name.blank?

    duplicate = Team.where("lower(name) = ?", name.downcase).where.not(id: id).exists?
    errors.add(:name, "já existe") if duplicate
  end

  def manager_is_active_member
    errors.add(:manager, "precisa ser um membro ativo da organização") unless Membership.active.exists?(user_id: manager_id)
  end
end
