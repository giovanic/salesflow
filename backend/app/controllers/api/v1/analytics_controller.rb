module Api
  module V1
    # Indicadores. Período em `from`/`to` (datas no fuso da organização; padrão: mês atual) e filtros
    # `team_id`/`user_id`, que só valem para quem tem `analytics.read_team` (ver Analytics::Audience).
    class AnalyticsController < ApplicationController
      before_action :require_organization!

      # Catálogo dos indicadores que podem ter meta.
      def metrics
        authorize :analytics, :metrics?
        render_data(Analytics.metrics_for_api)
      end

      def summary
        authorize :analytics, :summary?
        render_data(Analytics::Summary.call(period: period, audience: audience), meta: meta)
      end

      def productivity
        authorize :analytics, :productivity?
        render_data(Analytics::Productivity.call(period: period, audience: audience), meta: meta)
      end

      private

      def period = @period ||= Analytics::Period.parse(params.permit(:from, :to), time_zone: Current.organization.timezone)

      def audience
        @audience ||= Analytics::Audience.new(context: pundit_user, team_id: params[:team_id], user_id: params[:user_id])
      end

      def meta = { ignored_filters: audience.ignored_filters? }
    end
  end
end
