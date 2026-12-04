class User < ApplicationRecord
  PASSWORD_LENGTH = (10..72)

  has_secure_password
  has_many :sessions, dependent: :delete_all
  # Remoção em cascata pelo banco (FK on_delete: cascade).
  has_many :memberships

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, length: { maximum: 120 }
  validates :email, presence: true, length: { maximum: 254 },
    format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true
  validates :password, length: { in: PASSWORD_LENGTH }, allow_nil: true

  # Lista as participações do usuário em todas as organizações. Cruza organizações de
  # propósito (seletor de organização), por isso desliga o escopo de tenant explicitamente.
  def memberships_across_organizations
    ActsAsTenant.without_tenant do
      Membership.where(user: self).active.joins(:organization).merge(Organization.active)
        .includes(:organization, :role).order("organizations.name").to_a
    end
  end

  def membership_in(organization_id)
    ActsAsTenant.without_tenant do
      Membership.active.includes(:organization, :role)
        .find_by(user_id: id, organization_id: organization_id)
    end
  end
end
