class AddImapPolledAtToChannelAccounts < ActiveRecord::Migration[8.1]
  def change
    # Trava da leitura por IMAP (uma por conta por minuto), separada do último teste de conexão.
    add_column :channel_accounts, :imap_polled_at, :datetime
  end
end
