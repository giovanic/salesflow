class SuppressionSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, channel: record.channel, address: record.address, anonymized: record.anonymized?, reason: record.reason, notes: record.notes,
      created_by: record.created_by && { id: record.created_by.id, name: record.created_by.name },
      created_at: time(record.created_at)
    }
  end
end
