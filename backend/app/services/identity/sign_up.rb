module Identity
  class SignUp < ApplicationService
    def initialize(name:, email:, password:)
      @attributes = { name: name, email: email, password: password }
    end

    def call
      user = User.create!(@attributes)
      AuditLog.record!("user.signed_up", auditable: user, organization: nil)
      user
    end
  end
end
