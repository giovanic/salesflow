class PrivacyRequestSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, kind: record.kind, status: record.status,
      subject_name: record.subject_name, subject_email: record.subject_email, subject_phone: record.subject_phone,
      received_at: time(record.received_at), received_via: record.received_via,
      due_on: record.due_on.iso8601, overdue: record.overdue?,
      identity_verified_at: time(record.identity_verified_at), identity_verified_by: person(record.identity_verified_by),
      contact_ids: record.contact_ids, notes: record.notes, response: record.response,
      rejection_reason: record.rejection_reason,
      completed_at: time(record.completed_at), completed_by: person(record.completed_by),
      report_available: record.report_available?, report_expires_at: time(record.report_expires_at),
      created_by: person(record.created_by), created_at: time(record.created_at)
    }.merge(context[:detail] ? { contacts: contacts } : {})
  end

  private

  # Contatos marcados como o titular (anonimizado: o nome já é o marcador).
  def contacts
    Contact.where(id: record.contact_ids).order(:name).map do |contact|
      { id: contact.id, name: contact.name, anonymized: contact.anonymized? }
    end
  end

  def person(user) = user && { id: user.id, name: user.name }
end
