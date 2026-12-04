# Apaga o arquivo da exportação quando ela expira (o registro fica, para o histórico).
class DataExportPurgeJob < TenantJob
  queue_as :low

  def perform(_organization_id, export_id)
    DataExport.find_by(id: export_id)&.file&.purge
  end
end
