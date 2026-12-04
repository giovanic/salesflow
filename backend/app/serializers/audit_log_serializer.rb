class AuditLogSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, action: record.action, auditable_type: record.auditable_type,
      auditable_id: record.auditable_id, changeset: record.changeset, metadata: record.metadata,
      ip_address: record.ip_address, created_at: time(record.created_at),
      actor: record.actor && { id: record.actor.id, name: record.actor.name }
    }
  end
end
