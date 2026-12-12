class OrganizationSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, name: record.name, slug: record.slug, status: record.status,
      document: record.document, segment: record.segment, company_size: record.company_size,
      timezone: record.timezone, locale: record.locale,
      logo_version: record.logo_attachment&.blob_id,
      onboarding_completed: record.onboarding_completed?, auto_assign_available: record.auto_assign_available?,
      ai_enabled: Ai::Settings.new(record).enabled?, created_at: time(record.created_at)
    }
  end
end
