class ContactSerializer < ApplicationSerializer
  def self.ref(contact)
    contact && { id: contact.id, name: contact.name, email: contact.email, phone: contact.phone,
                 job_title: contact.job_title }
  end

  def as_json
    json = {
      id: record.id, name: record.name, email: record.email, phone: record.phone, job_title: record.job_title,
      linkedin_url: record.linkedin_url, notes: record.notes, source: record.source,
      legal_basis: record.legal_basis, company: CompanySerializer.ref(record.company),
      tags: TagSerializer.refs(record.tags), leads_count: context[:leads_count]&.fetch(record.id, 0),
      anonymized_at: time(record.anonymized_at),
      created_at: time(record.created_at), updated_at: time(record.updated_at)
    }.compact
    context[:detail] ? json.merge(privacy) : json
  end

  private

  # Ficha do contato: consentimento e bloqueio (supressão) por canal.
  def privacy
    consents = record.consents.includes(:recorded_by).index_by(&:channel)
    {
      consents: ContactConsent::CHANNELS.index_with { |channel| ContactConsentSerializer.one(consents[channel]) },
      suppressed: ContactConsent::CHANNELS.index_with do |channel|
        Suppression.suppressed?(channel, Privacy::Eligibility.address_for(record, channel))
      end
    }
  end
end
