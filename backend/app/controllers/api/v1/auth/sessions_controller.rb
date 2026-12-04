module Api
  module V1
    module Auth
      class SessionsController < ApplicationController
        allow_unauthenticated_access only: :create
        skip_after_action :verify_authorized
        rate_limit to: 10, within: 3.minutes, only: :create, with: -> { render_rate_limited }

        def create
          user = User.authenticate_by(email: params.require(:email), password: params.require(:password))
          unless user
            AuditLog.record!("user.sign_in_failed", organization: nil, metadata: { email: params[:email].to_s.downcase })
            raise ApplicationError::Unauthenticated, "E-mail ou senha inválidos"
          end

          start_session_for(user)
          AuditLog.record!("user.signed_in", auditable: user, organization: nil)
          render_data(MeSerializer.one(user, membership: user.membership_in(Current.session.current_organization_id)))
        end

        def destroy
          terminate_session
          head :no_content
        end
      end
    end
  end
end
