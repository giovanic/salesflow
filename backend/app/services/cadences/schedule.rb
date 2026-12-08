module Cadences
  # Agenda o próximo passo de uma inscrição (já travada por quem chama): espera do passo a partir de `from`,
  # ajustada à janela de envio quando o passo é e-mail ou WhatsApp. Sem próximo passo, conclui.
  module Schedule
    def self.next!(enrollment, from:)
      step = enrollment.next_step
      return complete!(enrollment, at: from) if step.nil?

      at = from + step.wait_minutes.minutes
      at = enrollment.cadence.window(enrollment.organization.timezone).next_open_at(at) if RunEnrollment::MESSAGE_KINDS.include?(step.kind)
      enrollment.update!(next_run_at: at)
    end

    def self.complete!(enrollment, at:)
      enrollment.update!(status: "completed", completed_at: at, next_run_at: nil)
      enrollment.lead.record_history!("cadence_completed", metadata: { "campaign_id" => enrollment.campaign_id })
    end
  end
end
