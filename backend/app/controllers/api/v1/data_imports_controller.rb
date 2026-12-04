module Api
  module V1
    # Importação em 3 passos: POST (upload) → PATCH (mapeamento e opções; devolve a pré-visualização)
    # → POST start (fila). GET mostra o andamento.
    class DataImportsController < ApplicationController
      before_action :require_organization!
      rate_limit to: 30, within: 1.hour, only: :create, by: -> { Current.user&.id || request.remote_ip },
        with: -> { render_rate_limited }

      def index
        authorize DataImport
        records, meta = paginate(policy_scope(DataImport).includes(:user).recent)
        render_data(DataImportSerializer.many(records), meta: meta)
      end

      def show
        import = find_import
        authorize import
        render_data(serialize(import))
      end

      def create
        import = DataImport.new(kind: params.require(:kind))
        authorize import
        import, created = Imports::Create.call(actor: Current.membership, kind: import.kind,
          file: params.require(:file), idempotency_key: request.headers["Idempotency-Key"])
        render_data(serialize(import), status: created ? :created : :ok)
      end

      def update
        import = find_import
        authorize import
        preview = Imports::Configure.call(actor: Current.membership, import: import,
          mapping: params[:mapping], options: options_params)
        render_data(serialize(import, preview: preview))
      end

      def start
        import = find_import
        authorize import
        Imports::Start.call(import: import)
        render_data(serialize(import), status: :accepted)
      end

      private

      def find_import = policy_scope(DataImport).includes(:user).find(params[:id])

      def options_params
        params.fetch(:options, {}).permit(:duplicate_strategy, :source, :legal_basis, :owner_id, :auto_assign, :pipeline_stage_id,
          tags: []).to_h
      end

      def serialize(import, preview: nil)
        DataImportSerializer.one(import, full: true, preview: preview,
          fields: Imports::Fields.for_api(import.kind), sample: (sample(import) if import.pending?))
      end

      # Primeiras linhas do arquivo, para a tela de mapeamento.
      def sample(import)
        import.file.open do |file|
          Imports::Reader.new(file.path, import.filename).headers_and_sample(5).last
        end
      rescue Imports::Reader::InvalidFile, ActiveStorage::FileNotFoundError
        []
      end
    end
  end
end
