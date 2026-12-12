module Privacy
  # Registra ou altera um incidente, com a mudança na auditoria (que é a prova do que foi feito e quando).
  class SaveIncident < ApplicationService
    ATTRIBUTES = [ :title, :detected_at, :occurred_at, :description, :affected_subjects, :risk_level, :containment,
                   :status, :anpd_notified_at, :subjects_notified_at, { data_categories: [] } ].freeze

    def initialize(incident:, attributes:)
      @incident = incident
      @attributes = attributes
    end

    def call
      new_record = @incident.new_record?
      @incident.assign_attributes(@attributes)
      @incident.created_by ||= Current.user if new_record
      transaction do
        @incident.save!
        changes = @incident.saved_changes.except("id", "organization_id", "created_by_id", "created_at", "updated_at")
        AuditLog.record!(event(new_record), auditable: @incident, changeset: new_record ? {} : changes) if new_record || changes.any?
      end
      @incident
    end

    private

    def event(new_record)
      return "privacy_incident.created" if new_record

      @incident.saved_change_to_closed_at? && @incident.closed? ? "privacy_incident.closed" : "privacy_incident.updated"
    end
  end
end
