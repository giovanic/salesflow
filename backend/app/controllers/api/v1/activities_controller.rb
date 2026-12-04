module Api
  module V1
    class ActivitiesController < ApplicationController
      before_action :require_organization!

      TARGETS = { lead_id: Lead, contact_id: Contact, company_id: Company }.freeze

      # Lista as atividades de um registro: ?lead_id= | ?contact_id= | ?company_id= (obrigatório).
      def index
        column, target = find_target
        authorize target, :show?
        scope = policy_scope(Activity).where(column => target.id).includes(:user).timeline
        scope = scope.where(kind: params[:kind]) if Activity::KINDS.include?(params[:kind])
        scope = scope.open_tasks if params[:open_tasks] == "true"
        records, meta = paginate(scope)
        render_data(ActivitySerializer.many(records, user_id: Current.user.id), meta: meta)
      end

      def create
        column, target = find_target
        activity = Activity.new(column => target.id)
        authorize activity
        Crm::SaveActivity.call(activity: activity, attributes: activity_params)
        render_data(ActivitySerializer.one(activity, user_id: Current.user.id), status: :created)
      end

      def update
        activity = find_activity
        authorize activity
        Crm::SaveActivity.call(activity: activity, attributes: activity_params)
        render_data(ActivitySerializer.one(activity, user_id: Current.user.id))
      end

      def destroy
        activity = find_activity
        authorize activity
        activity.destroy!
        head :no_content
      end

      private

      def find_activity = policy_scope(Activity).includes(:user, :lead, :contact, :company).find(params[:id])

      # O registro precisa estar visível para quem pede (lead de outro SDR → 404).
      def find_target
        column = TARGETS.keys.find { |key| params[key].present? }
        raise ActionController::ParameterMissing, :lead_id unless column

        [ column, policy_scope(TARGETS[column]).find(params[column]) ]
      end

      def activity_params = params.permit(*Crm::SaveActivity::ATTRIBUTES, :completed)
    end
  end
end
