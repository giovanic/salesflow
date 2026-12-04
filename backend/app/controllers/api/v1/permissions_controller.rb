module Api
  module V1
    class PermissionsController < ApplicationController
      skip_after_action :verify_authorized # catálogo estático, sem dados da organização

      def index
        render_data(Permissions.catalog_for_api)
      end
    end
  end
end
