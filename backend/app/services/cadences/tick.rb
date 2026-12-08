module Cadences
  # Varredura do motor (a cada minuto): inscrições ativas de campanhas em andamento com o passo vencido
  # viram um RunEnrollmentJob cada. Lotes de 200 com FOR UPDATE SKIP LOCKED (duas varreduras ao mesmo tempo
  # não pegam as mesmas linhas); repetir o job é seguro, o RunEnrollment confere de novo.
  class Tick < ApplicationService
    BATCH = 200
    MAX_BATCHES = 10

    def initialize(now: Time.current)
      @now = now
    end

    def call
      taken = []
      MAX_BATCHES.times do
        rows = transaction do
          due.where.not(id: taken).order(:next_run_at).limit(BATCH)
            .lock("FOR UPDATE OF cadence_enrollments SKIP LOCKED")
            .pluck("cadence_enrollments.organization_id", "cadence_enrollments.id")
        end
        rows.each { |organization_id, id| RunEnrollmentJob.perform_later(organization_id, id) }
        taken.concat(rows.map(&:last))
        break if rows.size < BATCH
      end
      taken.size
    end

    private

    def due
      CadenceEnrollment.joins(:campaign).where(status: "active", campaigns: { status: "running" })
        .where(next_run_at: ..@now)
    end
  end
end
