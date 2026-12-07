module Meetings
  # Agenda ou altera uma reunião. Reagendar e trocar o executivo só valem para reuniões agendadas.
  # Cada mudança relevante vai para o histórico do lead.
  class Save < ApplicationService
    ATTRIBUTES = %i[assigned_to_id booked_by_id scheduled_at duration_minutes location notes].freeze

    def initialize(meeting:, attributes:)
      @meeting = meeting
      @attributes = attributes.to_h.symbolize_keys.slice(*ATTRIBUTES)
      # Quem agendou recebe o crédito nos indicadores e metas: definido só na criação.
      @attributes.delete(:booked_by_id) if meeting.persisted?
    end

    def call
      new_record = @meeting.new_record?
      @meeting.assign_attributes(@attributes)
      if new_record
        @meeting.booked_by_id ||= Current.user&.id
        @meeting.created_by ||= Current.user
      end
      ensure_scheduled! unless new_record

      transaction do
        rescheduled = @meeting.will_save_change_to_scheduled_at? && !new_record
        reassigned = @meeting.will_save_change_to_assigned_to_id? && !new_record
        before = { scheduled_at: @meeting.scheduled_at_was, assigned_to: @meeting.assigned_to_id_was }
        @meeting.save!
        record_history!(new_record, rescheduled, reassigned, before)
      end
      @meeting
    end

    private

    def ensure_scheduled!
      return if @meeting.status_was == "scheduled"
      return unless @meeting.will_save_change_to_scheduled_at? || @meeting.will_save_change_to_assigned_to_id?

      raise ApplicationError::BusinessRule, "Só reuniões agendadas podem ser reagendadas ou reatribuídas"
    end

    def record_history!(new_record, rescheduled, reassigned, before)
      lead = @meeting.lead
      metadata = { "meeting_id" => @meeting.id }
      if new_record
        lead.record_history!("meeting_scheduled", { "scheduled_at" => [ nil, @meeting.scheduled_at.iso8601 ],
          "assigned_to" => [ nil, @meeting.assigned_to&.name ] }, metadata: metadata)
        return
      end
      if rescheduled
        lead.record_history!("meeting_rescheduled",
          { "scheduled_at" => [ before[:scheduled_at]&.iso8601, @meeting.scheduled_at.iso8601 ] }, metadata: metadata)
      end
      return unless reassigned

      previous = User.find_by(id: before[:assigned_to])&.name
      lead.record_history!("meeting_reassigned", { "assigned_to" => [ previous, @meeting.assigned_to&.name ] },
        metadata: metadata)
    end
  end
end
