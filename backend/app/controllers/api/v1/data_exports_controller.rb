module Api
  module V1
    class DataExportsController < ApplicationController
      FILTERS = (Crm::CompaniesQuery::FILTERS | Crm::ContactsQuery::FILTERS | Crm::LeadsQuery::FILTERS).freeze

      before_action :require_organization!
      rate_limit to: 30, within: 1.hour, only: :create, by: -> { Current.user&.id || request.remote_ip },
        with: -> { render_rate_limited }

      def index
        authorize DataExport
        records, meta = paginate(policy_scope(DataExport).recent)
        render_data(DataExportSerializer.many(records), meta: meta)
      end

      def show
        export = find_export
        authorize export
        render_data(DataExportSerializer.one(export))
      end

      # { resource: "leads", filters: { ...mesmos filtros da listagem } }
      def create
        export = DataExport.new(resource: params.require(:resource))
        authorize export
        export = Exports::Create.call(actor: Current.membership, resource: export.resource,
          filters: params.fetch(:filters, {}).permit(*FILTERS).to_h)
        render_data(DataExportSerializer.one(export), status: :accepted)
      end

      def download
        export = find_export
        authorize export
        raise ApplicationError.new("Arquivo expirado ou ainda não gerado", code: "gone", status: :gone) unless export.downloadable?

        AuditLog.record!("data_export.downloaded", auditable: export, changeset: { resource: export.resource })
        send_data export.file.download, filename: export.filename, type: "text/csv; charset=utf-8",
          disposition: "attachment"
      end

      private

      def find_export = policy_scope(DataExport).find(params[:id])
    end
  end
end
