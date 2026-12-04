module Api
  module V1
    class AuditLogsController < ApplicationController
      before_action :require_organization!

      def index
        authorize AuditLog
        scope = policy_scope(AuditLog).includes(:actor).recent
        scope = scope.where(action: params[:action_name]) if params[:action_name].present?
        records, meta = paginate(scope)
        render_data(AuditLogSerializer.many(records), meta: meta)
      end
    end
  end
end
