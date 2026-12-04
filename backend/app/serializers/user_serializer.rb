class UserSerializer < ApplicationSerializer
  def as_json
    { id: record.id, name: record.name, email: record.email, locale: record.locale,
      platform_admin: record.platform_admin }
  end
end
