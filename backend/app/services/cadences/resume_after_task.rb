module Cadences
  # Tarefa de um passo de ligação/tarefa concluída: o passo fica `done` e o próximo é agendado a partir da
  # conclusão (com a espera dele). Inscrição parada ou concluída só registra o passo.
  class ResumeAfterTask < ApplicationService
    def initialize(activity:)
      @activity = activity
    end

    def call
      run = CadenceStepRun.find_by(id: @activity.cadence_step_run_id)
      return if run.nil? || run.status != "waiting"

      enrollment = run.enrollment
      transaction do
        enrollment.lock!
        run.update!(status: "done")
        Schedule.next!(enrollment, from: @activity.completed_at) if enrollment.status.in?(CadenceEnrollment::RUNNING)
      end
    end
  end
end
