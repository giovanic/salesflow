class MembershipSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, status: record.status, created_at: time(record.created_at),
      user: { id: record.user.id, name: record.user.name, email: record.user.email },
      role: { id: record.role.id, key: record.role.key, name: record.role.name }
    }
  end
end
