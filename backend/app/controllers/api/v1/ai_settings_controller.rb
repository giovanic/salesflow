module Api
  module V1
    # Liga/desliga o AI Copilot na organização e ajusta os limites de consumo.
    class AiSettingsController < ApplicationController
      before_action :require_organization!

      def show
        authorize :ai_settings, :show?
        render_data(AiSettingsSerializer.one(Ai::Settings.new(Current.organization)))
      end

      def update
        authorize :ai_settings, :update?
        settings = Ai::Settings.new(Current.organization)
        settings.update!(params.permit(:enabled, :accept_terms, :monthly_credit_limit, :user_daily_limit), actor: Current.user)
        render_data(AiSettingsSerializer.one(settings))
      end
    end
  end
end
