module Api
  module V1
    # Registro de incidentes de segurança com dados pessoais (LGPD art. 48).
    class PrivacyIncidentsController < ApplicationController
      before_action :require_organization!

      def index
        authorize PrivacyIncident
        scope = policy_scope(PrivacyIncident).includes(:created_by).order(detected_at: :desc)
        scope = scope.where(status: params[:status]) if params[:status].present?
        records, meta = paginate(scope)
        render_data(PrivacyIncidentSerializer.many(records), meta: meta)
      end

      def show = render_data(PrivacyIncidentSerializer.one(find_incident))

      def create
        authorize PrivacyIncident
        render_data(PrivacyIncidentSerializer.one(save(PrivacyIncident.new)), status: :created)
      end

      def update = render_data(PrivacyIncidentSerializer.one(save(find_incident)))

      private

      def find_incident = policy_scope(PrivacyIncident).find(params[:id]).tap { |incident| authorize incident }

      def save(incident)
        Privacy::SaveIncident.call(incident: incident, attributes: params.permit(*Privacy::SaveIncident::ATTRIBUTES))
      end
    end
  end
end
