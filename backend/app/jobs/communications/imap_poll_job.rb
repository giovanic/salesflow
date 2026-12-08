module Communications
  # Lê uma caixa IMAP. A varredura enfileira a cada minuto; a trava em imap_polled_at garante uma
  # leitura por conta por minuto mesmo com jobs repetidos ou atrasados.
  class ImapPollJob < TenantJob
    queue_as :communications

    INTERVAL = 50.seconds

    def perform(_organization_id, account_id)
      account = ChannelAccount.active.find_by(id: account_id, provider: "smtp_imap")
      return if account.nil? || !claim(account)

      Messaging::ImapFetch.call(account: account)
    end

    private

    def claim(account)
      now = Time.current
      ChannelAccount.where(id: account.id).where("imap_polled_at IS NULL OR imap_polled_at < ?", now - INTERVAL)
        .update_all(imap_polled_at: now) == 1
    end
  end
end
