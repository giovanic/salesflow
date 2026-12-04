class DataImportSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, kind: record.kind, status: record.status, filename: record.filename,
      headers: record.headers, mapping: record.mapping, options: record.options,
      total_rows: record.total_rows, processed_rows: record.processed_rows,
      created_count: record.created_count, updated_count: record.updated_count,
      skipped_count: record.skipped_count, failed_count: record.failed_count,
      row_errors: context[:full] ? record.row_errors : nil, error_message: record.error_message,
      sample: context[:sample], fields: context[:fields], preview: context[:preview],
      user: record.user && { id: record.user.id, name: record.user.name },
      started_at: time(record.started_at), finished_at: time(record.finished_at), created_at: time(record.created_at)
    }.compact
  end
end
