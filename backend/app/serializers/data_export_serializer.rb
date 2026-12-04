class DataExportSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, resource: record.resource, status: record.status, filters: record.filters,
      row_count: record.row_count, error_message: record.error_message, downloadable: record.downloadable?,
      expires_at: time(record.expires_at), finished_at: time(record.finished_at), created_at: time(record.created_at)
    }
  end
end
