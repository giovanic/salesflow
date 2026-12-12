module Api
  module V1
    # Solicitações de titulares (LGPD art. 18): registro, identidade, conclusão.
    class PrivacyRequestsController < ApplicationController
      INCLUDES = [ :created_by, :completed_by, :identity_verified_by, { report_html_attachment: :blob } ].freeze

      before_action :require_organization!

      def index
        authorize PrivacyRequest
        scope = policy_scope(PrivacyRequest).includes(*INCLUDES).order(:due_on, :created_at)
        # `status=pending` junta abertas e em andamento.
        scope = scope.where(status: params[:status] == "pending" ? PrivacyRequest::PENDING : params[:status]) if params[:status].present?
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

      # Contatos que podem ser o titular, pelo e-mail e telefone da solicitação.
      def matches
        request = find_request(:show?)
        contacts = Privacy::LocateSubject.call(email: request.subject_email, phone: request.subject_phone)
        render_data({ contacts: contacts.map { |match| match_json(match) }, suppressions_count: suppressions_count(request) })
      end

      def contacts = render_request(Privacy::SaveRequest.select_contacts(find_request, params[:contact_ids]))

      # Irreversível: exige o nome do contato digitado.
      def anonymize
        request = find_request
        render_data(Privacy::SaveRequest.anonymize(request, confirmation: params[:confirmation]))
      end

      # Relatório de acesso em segundo plano; a tela consulta a solicitação até `report_available`.
      def report = render_request(Privacy::SaveRequest.request_report(find_request), status: :accepted)

      # ?file=html (padrão) ou json. `format` é do Rails e trocaria o tipo da resposta.
      def report_download
        request = find_request(:show?)
        unless request.report_available?
          raise ApplicationError.new("Relatório expirado ou ainda não gerado", code: "gone", status: :gone)
        end

        file = params[:file] == "json" ? request.report_json : request.report_html
        Privacy::SaveRequest.audit(request, "report_downloaded")
        send_data file.download, filename: file.filename.to_s, type: file.content_type, disposition: "attachment"
      end

      def suppress = render_data({ suppressed: Privacy::SaveRequest.suppress(find_request) })

      private

      def match_json(match)
        contact = match[:contact]
        { id: contact.id, name: contact.name, email: contact.email, phone: contact.phone,
          company: CompanySerializer.ref(contact.company) }.merge(match.except(:contact))
      end

      def suppressions_count(request)
        digests = { "email" => request.subject_email, "whatsapp" => request.subject_phone, "phone" => request.subject_phone }
          .filter_map { |channel, address| Privacy::AddressDigest.call(Current.organization.id, channel, address) }
        Suppression.where(address_digest: digests).count
      end

      def find_request(query = :update?)
        policy_scope(PrivacyRequest).find(params[:id]).tap { |request| authorize request, query }
      end

      def render_request(request, status: :ok)
        render_data(PrivacyRequestSerializer.one(request, detail: true), status: status)
      end
    end
  end
end
