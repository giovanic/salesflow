class RoleSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, key: record.key, name: record.name, description: record.description,
      system: record.system, editable: !record.owner?, permissions: record.permission_set,
      members_count: context[:members_count]&.fetch(record.id, 0)
    }.compact
  end
end
