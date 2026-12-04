module Api
  module V1
    # Especificação OpenAPI da API (gerada pelos request specs; ver spec/support/openapi.rb).
    class OpenapiController < ApplicationController
      allow_unauthenticated_access
      skip_after_action :verify_authorized

      def show
        send_file Rails.root.join("doc/openapi.yaml"), type: "application/yaml", disposition: "inline"
      end
    end
  end
end
