module Identity
  class ResetPassword < ApplicationService
    def initialize(token:, password:)
      @token = token
      @password = password
    end

    def call
      user = User.find_by_password_reset_token(@token.to_s)
      raise ApplicationError::InvalidToken unless user

      transaction do
        user.update!(password: @password)
        # Troca de senha encerra todas as sessões abertas.
        user.sessions.delete_all
        AuditLog.record!("user.password_reset", auditable: user, organization: nil)
      end
      user
    end
  end
end
