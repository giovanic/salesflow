# Participação de uma pessoa numa equipe. `receives_leads` diz se ela entra no rodízio.
class TeamMembership < ApplicationRecord
  acts_as_tenant :organization

  belongs_to :team
  belongs_to :user

  validates_uniqueness_to_tenant :user_id, message: "já está em outra equipe"
  validate :user_is_active_member, if: :will_save_change_to_user_id?

  private

  def user_is_active_member
    return if user_id.nil? || Membership.active.exists?(user_id: user_id)

    errors.add(:user, "precisa ser um membro ativo da organização")
  end
end
