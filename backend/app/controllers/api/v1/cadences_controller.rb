module Api
  module V1
    class CadencesController < ApplicationController
      before_action :require_organization!

      def index
        authorize Cadence
        cadences = policy_scope(Cadence).includes(:steps).order(Arel.sql("lower(cadences.name)"))
        cadences = cadences.where(status: params[:status]) if params[:status].present?
        render_data(CadenceSerializer.many(cadences, **counts))
      end

      def show
        cadence = find_cadence
        authorize cadence
        render_data(CadenceSerializer.one(cadence, **counts))
      end

      def create
        authorize Cadence
        cadence = Cadences::Save.call(cadence: Cadence.new, attributes: cadence_params)
        render_data(CadenceSerializer.one(cadence, **counts), status: :created)
      end

      def update
        cadence = find_cadence
        authorize cadence
        Cadences::Save.call(cadence: cadence, attributes: cadence_params)
        render_data(CadenceSerializer.one(cadence.reload, **counts))
      end

      def destroy
        cadence = find_cadence
        authorize cadence
        cadence.destroy!
        head :no_content
      end

      def duplicate
        cadence = find_cadence
        authorize cadence
        copy = Cadences::Duplicate.call(cadence: cadence)
        render_data(CadenceSerializer.one(copy, **counts), status: :created)
      end

      def preview
        cadence = find_cadence
        authorize cadence
        lead = policy_scope(Lead).includes(contact: :company).find(params.require(:lead_id))
        render_data(Cadences::Preview.call(cadence: cadence, lead: lead, sender: lead.owner || Current.user))
      end

      private

      def find_cadence = policy_scope(Cadence).includes(:steps).find(params[:id])

      def cadence_params
        params.permit(*Cadences::Save::ATTRIBUTES, send_days: [],
          steps: [ :id, *Cadences::Save::STEP_ATTRIBUTES, { template_params: [] } ]).tap do |permitted|
          # `steps: []` vazio não chega pelo permit; manter a intenção de limpar a lista.
          permitted[:steps] = [] if params.key?(:steps) && params[:steps].blank?
        end
      end

      def counts = { campaigns_count: Campaign.group(:cadence_id).count }
    end
  end
end
