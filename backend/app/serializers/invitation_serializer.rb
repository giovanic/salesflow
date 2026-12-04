class InvitationSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, email: record.email, status: record.status,
      expires_at: time(record.expires_at), created_at: time(record.created_at),
      role: { id: record.role.id, key: record.role.key, name: record.role.name },
      invited_by: record.invited_by && { id: record.invited_by.id, name: record.invited_by.name }
    }
  end
end
