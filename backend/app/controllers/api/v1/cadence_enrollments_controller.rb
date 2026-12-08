module Api
  module V1
    # Inscrições em cadência: lista da campanha (filtro por situação) e bloco "Cadência" da ficha do lead.
    class CadenceEnrollmentsController < ApplicationController
      INCLUDES = [ :campaign, { cadence: :steps }, { lead: %i[contact company] } ].freeze

      before_action :require_organization!

      def index
        authorize CadenceEnrollment
        scope = policy_scope(CadenceEnrollment).includes(*INCLUDES).order(created_at: :desc)
        scope = scope.where(campaign_id: params[:campaign_id]) if params[:campaign_id].present?
        scope = scope.where(lead_id: params[:lead_id]) if params[:lead_id].present?
        scope = scope.where(status: params[:status]) if params[:status].present?
        records, meta = paginate(scope)
        render_data(CadenceEnrollmentSerializer.many(records, policy_context: pundit_user), meta: meta)
      end

      def status
        enrollment = policy_scope(CadenceEnrollment).includes(*INCLUDES).find(params[:id])
        authorize enrollment, :status?
        Cadences::ChangeEnrollmentStatus.call(enrollment: enrollment, status: params.require(:status))
        render_data(CadenceEnrollmentSerializer.one(enrollment.reload, policy_context: pundit_user))
      end
    end
  end
end
