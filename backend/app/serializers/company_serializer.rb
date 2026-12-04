class CompanySerializer < ApplicationSerializer
  def self.ref(company) = company && { id: company.id, name: company.name, domain: company.domain }

  def as_json
    {
      id: record.id, name: record.name, legal_name: record.legal_name, document: record.document,
      domain: record.domain, website: record.website, phone: record.phone, segment: record.segment,
      size: record.size, city: record.city, state: record.state, linkedin_url: record.linkedin_url,
      description: record.description, source: record.source, tags: TagSerializer.refs(record.tags),
      contacts_count: context[:contacts_count]&.fetch(record.id, 0),
      leads_count: context[:leads_count]&.fetch(record.id, 0),
      created_at: time(record.created_at), updated_at: time(record.updated_at)
    }.compact
  end
end
