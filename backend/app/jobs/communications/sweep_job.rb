module Communications
  # Rede de segurança do outbox, a cada minuto (sidekiq-cron, config/schedule.yml). Varre todas as
  # organizações; cada entrega roda num TenantJob com a organização da mensagem.
  #   - mensagens na fila com a nova tentativa vencida, de conta ativa, paradas há mais de 1 min
  #     (as recém-criadas já têm o job do after_commit);
  #   - mensagens presas em "sending" há mais de 10 min (processo morreu no meio) voltam para a fila.
  class SweepJob < ApplicationJob
    queue_as :low

    BATCH = 500
    STALE_SENDING = 10.minutes
    FRESH = 1.minute

    def perform
      ActsAsTenant.without_tenant do
        release_stuck.each { |organization_id, id| DeliverMessageJob.perform_later(organization_id, id) }
        due_messages.each { |organization_id, id| DeliverMessageJob.perform_later(organization_id, id) }
      end
    end

    private

    def release_stuck
      stuck = Message.where(status: "sending").where(updated_at: ...STALE_SENDING.ago).limit(BATCH)
        .pluck(:organization_id, :id)
      Message.where(id: stuck.map(&:last), status: "sending").update_all(status: "queued", next_attempt_at: nil,
        updated_at: Time.current)
      stuck
    end

    def due_messages
      now = Time.current
      Message.joins(:channel_account).merge(ChannelAccount.unscoped.where(status: "active"))
        .where(status: "queued").where("messages.next_attempt_at IS NULL OR messages.next_attempt_at <= ?", now)
        .where(messages: { updated_at: ...FRESH.ago }).order("messages.next_attempt_at NULLS FIRST")
        .limit(BATCH).pluck("messages.organization_id", "messages.id")
    end
  end
end
