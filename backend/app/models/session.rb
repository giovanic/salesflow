class Session < ApplicationRecord
  LIFETIME = 30.days
  TOUCH_INTERVAL = 5.minutes

  belongs_to :user
  belongs_to :current_organization, class_name: "Organization", optional: true

  before_validation :set_lifetime, on: :create

  scope :active, -> { where("expires_at > ?", Time.current) }

  def expired? = expires_at <= Time.current

  def touch_activity!
    return if last_active_at > TOUCH_INTERVAL.ago

    update_columns(last_active_at: Time.current)
  end

  private

  def set_lifetime
    self.last_active_at ||= Time.current
    self.expires_at ||= LIFETIME.from_now
  end
end
