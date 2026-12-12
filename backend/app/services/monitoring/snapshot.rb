require "sidekiq/api"

module Monitoring
  # Situação da plataforma para o monitor externo (GET /health/metrics): só números, sem dado de cliente.
  # `alerts` diz o que precisa de alguém agora; os limites ficam aqui e no docs/OPERATIONS.md.
  class Snapshot < ApplicationService
    QUEUE_LATENCY = 5.minutes
    MESSAGE_DELAY = 10.minutes
    WEBHOOK_DELAY = 10.minutes
    CRON_DELAY = 5.minutes
    EVERY_MINUTE = "communications_sweep".freeze

    def call
      metrics = { queues: queues, sidekiq: sidekiq, late_messages: late_messages, late_webhooks: late_webhooks }
      { alerts: alerts(metrics), **metrics }
    end

    private

    def queues = Sidekiq::Queue.all.to_h { |queue| [ queue.name, { size: queue.size, latency_seconds: queue.latency.round } ] }

    def sidekiq
      stats = Sidekiq::Stats.new
      { processes: stats.processes_size, retries: stats.retry_size, dead: stats.dead_size,
        cron_last_run_at: cron_last_run&.utc&.iso8601 }
    end

    # Mensagem na fila que já deveria ter saído, de conta ativa.
    def late_messages
      ActsAsTenant.without_tenant do
        Message.joins(:channel_account).merge(ChannelAccount.unscoped.where(status: "active")).where(status: "queued", organization_id: serving)
          .where("COALESCE(messages.next_attempt_at, messages.created_at) < ?", MESSAGE_DELAY.ago).count
      end
    end

    def late_webhooks
      ActsAsTenant.without_tenant { WebhookEvent.where(status: "pending", organization_id: serving, received_at: ...WEBHOOK_DELAY.ago).count }
    end

    # Os jobs de organização suspensa são descartados: o que ficou na fila dela não é atraso.
    def serving = Organization.where(status: "active").select(:id)

    def cron_last_run
      return @cron_last_run if defined?(@cron_last_run)

      @cron_last_run = Sidekiq::Cron::Job.find(EVERY_MINUTE)&.last_enqueue_time
    end

    def alerts(metrics)
      slow = metrics[:queues].select { |_, queue| queue[:latency_seconds] > QUEUE_LATENCY }.keys
      [
        ("sidekiq_down" if metrics[:sidekiq][:processes].zero?),
        ("cron_stopped" if cron_last_run.nil? || cron_last_run < CRON_DELAY.ago),
        *slow.map { |name| "queue_slow:#{name}" },
        ("messages_late" if metrics[:late_messages].positive?),
        ("webhooks_late" if metrics[:late_webhooks].positive?),
        ("rls_off" unless RowLevelSecurity.active?)
      ].compact
    end
  end
end
