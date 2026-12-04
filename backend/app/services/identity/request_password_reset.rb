module Identity
  # Resposta é sempre a mesma, exista ou não o e-mail (evita enumeração de contas).
  class RequestPasswordReset < ApplicationService
    def initialize(email:)
      @email = email.to_s.strip.downcase
    end

    def call
      user = User.find_by(email: @email)
      PasswordResetDeliveryJob.perform_later(user.id) if user
      nil
    end
  end
end
