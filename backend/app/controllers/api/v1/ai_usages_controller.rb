module Api
  module V1
    # Consumo do AI Copilot no mês (`month=AAAA-MM`, padrão: o mês atual no fuso da organização).
    class AiUsagesController < ApplicationController
      before_action :require_organization!

      def show
        authorize :ai_usage, :show?
        organization = Current.organization
        usage = Ai::Usage.call(organization: organization, month: month(organization), user: Current.user,
          mine_only: !policy(:ai_usage).organization?)
        render_data(AiUsageSerializer.one(usage))
      end

      private

      def month(organization)
        return ActiveSupport::TimeZone[organization.timezone].today.beginning_of_month if params[:month].blank?

        Date.strptime(params[:month].to_s, "%Y-%m")
      rescue Date::Error
        raise ApplicationError::BusinessRule.new("Mês inválido (use AAAA-MM)", code: "validation_failed")
      end
    end
  end
end
