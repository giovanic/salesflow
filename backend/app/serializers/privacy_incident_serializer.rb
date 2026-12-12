class PrivacyIncidentSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, title: record.title, status: record.status, risk_level: record.risk_level,
      detected_at: time(record.detected_at), occurred_at: time(record.occurred_at), description: record.description,
      data_categories: record.data_categories, affected_subjects: record.affected_subjects,
      containment: record.containment, anpd_notified_at: time(record.anpd_notified_at),
      subjects_notified_at: time(record.subjects_notified_at), notification_due_on: record.notification_due_on.iso8601,
      notification_pending: record.notification_pending?, closed_at: time(record.closed_at),
      created_by: record.created_by && { id: record.created_by.id, name: record.created_by.name },
      created_at: time(record.created_at)
    }
  end
end
