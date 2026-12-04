class PasswordResetDeliveryJob < ApplicationJob
  queue_as :critical

  def perform(user_id)
    user = User.find_by(id: user_id)
    IdentityMailer.password_reset(user).deliver_now if user
  end
end
