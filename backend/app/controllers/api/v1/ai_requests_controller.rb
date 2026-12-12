module Api
  module V1
    # Pedidos ao AI Copilot. O pedido é processado em segundo plano: a tela consulta GET /ai_requests/:id até
    # o status sair de pending/running. Feedback e "usado" só registram; nenhuma rota daqui muda o CRM.
    class AiRequestsController < ApplicationController
      SUBJECT_PARAMS = %i[lead_id conversation_id meeting_id cadence_id].freeze
      REQUEST_PARAMS = %i[tom instrucao posicao from to team_id].freeze

      before_action :require_organization!
      rate_limit to: 10, within: 1.minute, only: :create, by: -> { Current.user&.id || request.remote_ip },
        with: -> { render_rate_limited }

      def index
        authorize AiRequest
        scope = policy_scope(AiRequest).where(params.permit(:feature, *SUBJECT_PARAMS).to_h)
        if ActiveModel::Type::Boolean.new.cast(params[:latest])
          # Sem resultado (retenção ou anonimização), o pedido concluído não serve mais para a ficha.
          latest = scope.where(status: %w[pending running succeeded])
            .where("ai_requests.status <> 'succeeded' OR ai_requests.result IS NOT NULL")
            .select("DISTINCT ON (ai_requests.feature) ai_requests.*")
            .order("ai_requests.feature, ai_requests.created_at DESC")
          return render_data(AiRequestSerializer.many(latest))
        end

        records, meta = paginate(scope.order(created_at: :desc))
        render_data(AiRequestSerializer.many(records), meta: meta)
      end

      def show
        render_data(AiRequestSerializer.one(find_request(:show?)))
      end

      def create
        authorize AiRequest
        feature = Ai::Features.fetch(params.require(:feature))
        request, reused = Ai::CreateRequest.call(context: pundit_user, feature: feature.key,
          record_id: feature.subject_column && params.require(feature.subject_column),
          params: params.fetch(:params, {}).permit(*REQUEST_PARAMS).to_h, force: params[:force])
        render_data(AiRequestSerializer.one(request), status: reused ? :ok : :accepted)
      end

      def feedback
        request = find_request(:feedback?)
        unless AiRequest::FEEDBACKS.include?(params[:rating])
          raise ApplicationError::BusinessRule.new("Avaliação inválida", code: "validation_failed")
        end

        request.update!(feedback: params[:rating], feedback_comment: params[:comment].to_s.strip.presence, feedback_at: Time.current)
        render_data(AiRequestSerializer.one(request))
      end

      def applied
        request = find_request(:applied?)
        request.update!(applied_at: Time.current, applied_action: params[:applied_action].to_s.truncate(50).presence)
        render_data(AiRequestSerializer.one(request))
      end

      private

      def find_request(query)
        request = policy_scope(AiRequest).find(params[:id])
        authorize request, query
        request
      end
    end
  end
end
