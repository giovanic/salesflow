# Gera o arquivo de uma exportação com a visibilidade de quem pediu (revalidada na execução).
class DataExportJob < TenantJob
  queue_as :default

  def perform(_organization_id, export_id)
    export = DataExport.find(export_id)
    return unless export.queued?

    membership = export.user&.membership_in(export.organization_id)
    context = AuthorizationContext.new(user: export.user, membership: membership)
    unless membership && DataExportPolicy.new(context, export).create?
      return export.update!(status: "failed", error_message: "Quem pediu a exportação não tem mais permissão")
    end

    export.update!(status: "processing")
    count = Current.set(user: export.user, membership: membership) do
      Exports::Generate.call(export: export, context: context)
    end
    export.update!(status: "completed", row_count: count, finished_at: Time.current,
      expires_at: DataExport::TTL.from_now)
    DataExportPurgeJob.set(wait_until: export.expires_at).perform_later(export.organization_id, export.id)
  rescue StandardError => e
    Rails.error.report(e, handled: true, context: { data_export_id: export_id })
    export&.update!(status: "failed", error_message: "Erro inesperado ao gerar o arquivo")
  end
end
