module Api
  module V1
    module Auth
      class PasswordsController < ApplicationController
        allow_unauthenticated_access
        skip_after_action :verify_authorized
        rate_limit to: 5, within: 15.minutes, only: :create, with: -> { render_rate_limited }
        rate_limit to: 10, within: 15.minutes, only: :update, with: -> { render_rate_limited }

        # Sempre 202, exista ou não a conta.
        def create
          Identity::RequestPasswordReset.call(email: params.require(:email))
          head :accepted
        end

        def update
          Identity::ResetPassword.call(token: params[:token], password: params.require(:password))
          head :no_content
        end
      end
    end
  end
end
