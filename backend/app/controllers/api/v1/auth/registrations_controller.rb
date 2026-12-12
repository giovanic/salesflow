module Api
  module V1
    module Auth
      class RegistrationsController < ApplicationController
        allow_unauthenticated_access
        skip_after_action :verify_authorized
        # Por IP: um time inteiro aceitando convites sai pela mesma rede do escritório.
        rate_limit to: 60, within: 1.hour, only: :create, with: -> { render_rate_limited }

        def create
          user = Identity::SignUp.call(**params.permit(:name, :email, :password).to_h.symbolize_keys
            .reverse_merge(name: nil, email: nil, password: nil))
          start_session_for(user)
          render_data(MeSerializer.one(user), status: :created)
        end
      end
    end
  end
end
