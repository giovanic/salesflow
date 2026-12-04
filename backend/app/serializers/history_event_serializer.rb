class HistoryEventSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, action: record.action, changeset: record.changeset, metadata: record.metadata,
      actor: record.actor && { id: record.actor.id, name: record.actor.name }, created_at: time(record.created_at)
    }
  end
end
