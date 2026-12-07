class CreateWebhookEvents < ActiveRecord::Migration[8.1]
  def change
    # Um registro por evento do provedor (cada status, cada mensagem recebida). O índice único pelo id
    # externo na conta é o que torna o webhook repetido inofensivo.
    create_table :webhook_events, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :channel_account_id, null: false
      t.string :provider, null: false
      t.string :external_id, null: false
      t.string :event_type, null: false
      t.jsonb :payload, null: false, default: {}
      t.string :status, null: false, default: "pending"
      t.integer :attempts, null: false, default: 0
      t.string :error_message, limit: 500
      t.datetime :received_at, null: false
      t.datetime :processed_at
      t.timestamps
    end
    add_index :webhook_events, %i[organization_id id], unique: true
    add_index :webhook_events, %i[channel_account_id external_id], unique: true
    add_index :webhook_events, %i[status updated_at], where: "status IN ('pending', 'processing')",
      name: "index_webhook_events_pending"
    add_foreign_key :webhook_events, :channel_accounts, column: %i[organization_id channel_account_id],
      primary_key: %i[organization_id id], on_delete: :cascade
    add_check_constraint :webhook_events, "status IN ('pending', 'processing', 'processed', 'failed', 'ignored')",
      name: "webhook_events_status_check"

    # Confirmação de descadastro (e avisos de privacidade): entregue mesmo para quem acabou de sair.
    add_column :messages, :compliance_notice, :boolean, null: false, default: false
  end
end
