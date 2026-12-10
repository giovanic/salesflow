module Api
  module V1
    # Lista de supressão da organização (LGPD). Incluir e remover vão para a auditoria; remover exige motivo.
    class SuppressionsController < ApplicationController
      before_action :require_organization!

      def index
        authorize Suppression
        scope = policy_scope(Suppression).includes(:created_by).order(created_at: :desc)
        scope = scope.search(params[:q]) if params[:q].present?
        scope = scope.where(channel: params[:channel]) if params[:channel].present?
        records, meta = paginate(scope)
        render_data(SuppressionSerializer.many(records), meta: meta)
      end

      def create
        authorize Suppression
        suppression = Privacy::Suppress.call(channel: params.require(:channel), address: params.require(:address),
          reason: "manual", notes: params[:notes], audit: true)
        render_data(SuppressionSerializer.one(suppression), status: :created)
      end

      def destroy
        suppression = policy_scope(Suppression).find(params[:id])
        authorize suppression
        if suppression.anonymized?
          raise ApplicationError::BusinessRule.new("Supressão de titular anonimizado não pode ser removida",
            code: "erasure_locked")
        end

        reason = params[:reason].to_s.strip
        raise ApplicationError::BusinessRule, "Informe o motivo da remoção" if reason.empty?

        suppression.transaction do
          AuditLog.record!("suppression.removed", auditable: suppression, metadata: {
            "channel" => suppression.channel, "address" => suppression.address,
            "original_reason" => suppression.reason, "reason" => reason.truncate(300)
          })
          suppression.destroy!
        end
        head :no_content
      end
    end
  end
end
