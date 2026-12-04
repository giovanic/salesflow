class OrganizationSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, name: record.name, slug: record.slug, status: record.status,
      document: record.document, segment: record.segment, company_size: record.company_size,
      timezone: record.timezone, locale: record.locale,
      onboarding_completed: record.onboarding_completed?, created_at: time(record.created_at)
    }
  end
end
