module Api
  module V1
    # Troca a organização ativa da sessão. O vínculo é validado no servidor.
    class SessionsController < ApplicationController
      skip_after_action :verify_authorized

      def update
        membership = Current.user.membership_in(params.require(:organization_id))
        raise ActiveRecord::RecordNotFound unless membership&.organization&.active?

        Current.session.update!(current_organization: membership.organization)
        render_data(MeSerializer.one(Current.user, membership: membership))
      end
    end
  end
end
