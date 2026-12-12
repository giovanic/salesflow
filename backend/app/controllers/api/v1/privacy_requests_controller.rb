module Api
  module V1
    # Solicitações de titulares (LGPD art. 18): registro, identidade, conclusão.
    class PrivacyRequestsController < ApplicationController
      INCLUDES = [ :created_by, :completed_by, :identity_verified_by, { report_html_attachment: :blob } ].freeze

      before_action :require_organization!

      def index
        authorize PrivacyRequest
        scope = policy_scope(PrivacyRequest).includes(*INCLUDES).order(:due_on, :created_at)
        scope = scope.where(status: params[:status]) if params[:status].present?
        scope = scope.where(kind: params[:kind]) if params[:kind].present?
        scope = scope.overdue if params[:overdue] == "1"
        records, meta = paginate(scope)
        render_data(PrivacyRequestSerializer.many(records), meta: meta)
      end

      def show = render_request(find_request(:show?))

      def create
        authorize PrivacyRequest
        request = Privacy::SaveRequest.create(params.permit(*Privacy::SaveRequest::CREATE_ATTRIBUTES))
        render_request(request, status: :created)
      end

      def update
        render_request(Privacy::SaveRequest.update(find_request, params.permit(*Privacy::SaveRequest::UPDATE_ATTRIBUTES)))
      end

      def verify_identity = render_request(Privacy::SaveRequest.verify_identity(find_request))

      def complete = render_request(Privacy::SaveRequest.complete(find_request, response: params[:response]))

      def reject = render_request(Privacy::SaveRequest.reject(find_request, reason: params[:rejection_reason]))

      private

      def find_request(query = :update?)
        policy_scope(PrivacyRequest).find(params[:id]).tap { |request| authorize request, query }
      end

      def render_request(request, status: :ok)
        render_data(PrivacyRequestSerializer.one(request), status: status)
      end
    end
  end
end
