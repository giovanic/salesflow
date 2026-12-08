module Cadences
  # Pausar, retomar ou encerrar (`manual`) a cadência de um lead. Retomar não dispara atrasado em rajada:
  # o passo vencido sai uma vez, no próximo horário da janela (RunEnrollment), e quem espera uma tarefa
  # continua esperando.
  class ChangeEnrollmentStatus < ApplicationService
    def initialize(enrollment:, status:)
      @enrollment = enrollment
      @status = status.to_s
    end

    def call
      return Interrupt.call(enrollment: @enrollment, reason: "manual", by: Current.user) if @status == "stopped"

      transaction do
        @enrollment.lock!
        next if @enrollment.status == @status

        case [ @enrollment.status, @status ]
        when %w[active paused] then @enrollment.update!(status: "paused")
        when %w[paused active] then resume
        else raise ApplicationError::BusinessRule, "Não é possível mudar a cadência de #{@enrollment.status} para #{@status}"
        end
      end
      @enrollment
    end

    private

    def resume
      raise ApplicationError::BusinessRule, "A campanha foi encerrada" if @enrollment.campaign.finished?

      waiting_task = @enrollment.step_runs.exists?(status: "waiting")
      next_run_at = @enrollment.next_run_at
      next_run_at ||= Time.current if !waiting_task && @enrollment.campaign.started_at
      @enrollment.update!(status: "active", next_run_at: next_run_at)
    end
  end
end
