module Ai
  # A cada minuto (sidekiq-cron): pedido aberto há mais de 5 min (job perdido, processo morto) vira falha
  # por tempo esgotado e libera a reserva do limite mensal. Varre todas as organizações.
  class SweepJob < ApplicationJob
    queue_as :low

    STALE = 5.minutes

    def perform
      ActsAsTenant.without_tenant do
        now = Time.current
        AiRequest.open.where(created_at: ...STALE.ago)
          .update_all(status: "failed", error_code: "timeout", reserved_micros: 0, finished_at: now, updated_at: now)
      end
    end
  end
end
