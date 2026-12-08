class ContactConsentSerializer < ApplicationSerializer
  def as_json
    {
      channel: record.channel, status: record.status, source: record.source, recorded_at: time(record.recorded_at),
      recorded_by: record.recorded_by && { id: record.recorded_by.id, name: record.recorded_by.name }
    }
  end
end
