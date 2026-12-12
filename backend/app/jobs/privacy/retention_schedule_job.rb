module Privacy
  # Todo dia às 3h UTC (config/schedule.yml): apaga as sessões vencidas (que não têm organização) e enfileira a
  # retenção de cada organização ativa.
  class RetentionScheduleJob < ApplicationJob
    queue_as :low

    SESSIONS = 30.days

    def perform
      Session.where(expires_at: ...SESSIONS.ago).delete_all
      Organization.where(status: "active").ids.each { |id| RetentionJob.perform_later(id) }
    end
  end
end
