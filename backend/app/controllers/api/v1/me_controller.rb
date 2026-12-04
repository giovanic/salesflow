module Api
  module V1
    class MeController < ApplicationController
      skip_after_action :verify_authorized

      def show
        render_data(MeSerializer.one(Current.user, membership: Current.membership))
      end
    end
  end
end
