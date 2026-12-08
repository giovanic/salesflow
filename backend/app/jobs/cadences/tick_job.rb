module Cadences
  # Motor das cadências, a cada minuto (sidekiq-cron, config/schedule.yml). Varre todas as organizações;
  # cada passo roda num RunEnrollmentJob com a organização da inscrição.
  class TickJob < ApplicationJob
    queue_as :low

    def perform
      ActsAsTenant.without_tenant { Tick.call }
    end
  end
end
