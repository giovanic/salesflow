module Cadences
  # Para a cadência de um lead (spec §6, Interrupções), sempre com a linha da inscrição travada: quem envia
  # (Messaging::Deliver) trava a mesma linha, então a mensagem já na fila de uma inscrição parada é cancelada.
  # Só mexe em inscrição ativa ou pausada; concluída ou já parada fica como está.
  class Interrupt < ApplicationService
    def self.for_lead(lead, reason:, by: nil)
      enrollments = CadenceEnrollment.running.where(lead_id: lead.id)
      enrollments = enrollments.joins(:cadence).where(cadences: { stop_on_meeting: true }) if reason == "meeting_booked"
      enrollments.to_a.each { |enrollment| call(enrollment: enrollment, reason: reason, by: by) }
    end

    def self.for_contacts(contacts, reason:)
      ids = Array(contacts).map(&:id)
      return if ids.empty?

      CadenceEnrollment.running.where(contact_id: ids).to_a.each { |enrollment| call(enrollment: enrollment, reason: reason) }
    end

    def initialize(enrollment:, reason:, by: nil)
      @enrollment = enrollment
      @reason = reason
      @by = by
    end

    def call
      CadenceEnrollment.transaction(requires_new: true) do
        @enrollment.lock!
        next @enrollment unless @enrollment.status.in?(CadenceEnrollment::RUNNING)

        @enrollment.update!(status: "stopped", stop_reason: @reason, stopped_at: Time.current, stopped_by: @by || Current.user,
          next_run_at: nil)
        @enrollment.lead.record_history!("cadence_stopped",
          metadata: { "campaign_id" => @enrollment.campaign_id, "reason" => @reason })
        @enrollment
      end
    end
  end
end
