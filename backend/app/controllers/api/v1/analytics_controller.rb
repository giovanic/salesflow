module Api
  module V1
    class AnalyticsController < ApplicationController
      before_action :require_organization!

      # Catálogo dos indicadores que podem ter meta.
      def metrics
        authorize :analytics, :metrics?
        render_data(Analytics.metrics_for_api)
      end
    end
  end
end
