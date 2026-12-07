class CreateMessaging < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :contact_id, null: false
      t.uuid :lead_id
      t.string :channel, null: false
      t.uuid :channel_account_id
      t.string :status, null: false, default: "open"
      t.string :subject
      t.integer :unread_count, null: false, default: 0
      t.datetime :last_message_at
      t.datetime :last_inbound_at
      t.timestamps
    end
    add_index :conversations, %i[organization_id id], unique: true
    add_index :conversations, %i[organization_id contact_id channel channel_account_id], unique: true,
      name: "index_conversations_one_per_contact_channel_account"
    add_index :conversations, %i[organization_id status last_message_at]
    add_index :conversations, %i[organization_id lead_id]
    add_foreign_key :conversations, :contacts, column: %i[organization_id contact_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_check_constraint :conversations, "channel IN ('email', 'whatsapp')", name: "conversations_channel_check"
    add_check_constraint :conversations, "status IN ('open', 'closed')", name: "conversations_status_check"

    # A tabela é o outbox: a mensagem nasce "queued" na mesma transação de quem a pediu.
    create_table :messages, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :conversation_id, null: false
      t.uuid :contact_id, null: false
      t.uuid :lead_id
      t.uuid :channel_account_id
      t.uuid :step_run_id
      t.references :sent_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.string :direction, null: false
      t.string :channel, null: false
      t.string :status, null: false
      t.string :idempotency_key
      t.string :provider_message_id
      t.string :email_message_id
      t.string :in_reply_to
      t.string :subject
      t.text :body
      t.string :template_name
      t.string :template_language
      t.jsonb :template_params, null: false, default: []
      t.string :to_address
      t.string :from_address
      t.integer :attempts, null: false, default: 0
      t.datetime :next_attempt_at
      t.string :error_code
      t.string :error_message, limit: 500
      t.datetime :sent_at
      t.datetime :delivered_at
      t.datetime :read_at
      t.datetime :received_at
      t.timestamps
    end
    add_index :messages, %i[organization_id id], unique: true
    add_index :messages, %i[organization_id idempotency_key], unique: true, where: "idempotency_key IS NOT NULL"
    add_index :messages, %i[channel_account_id provider_message_id], unique: true, where: "provider_message_id IS NOT NULL"
    add_index :messages, %i[organization_id email_message_id], where: "email_message_id IS NOT NULL"
    add_index :messages, %i[organization_id conversation_id created_at]
    add_index :messages, %i[organization_id contact_id created_at]
    add_index :messages, %i[organization_id step_run_id], where: "step_run_id IS NOT NULL"
    add_index :messages, %i[status next_attempt_at], where: "status IN ('queued', 'sending')",
      name: "index_messages_pending_delivery"
    add_index :messages, %i[channel_account_id sent_at], where: "direction = 'outbound'"
    add_foreign_key :messages, :conversations, column: %i[organization_id conversation_id],
      primary_key: %i[organization_id id], on_delete: :cascade
    add_foreign_key :messages, :contacts, column: %i[organization_id contact_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_check_constraint :messages, "direction IN ('outbound', 'inbound')", name: "messages_direction_check"
    add_check_constraint :messages, "channel IN ('email', 'whatsapp')", name: "messages_channel_check"
    add_check_constraint :messages,
      "status IN ('queued', 'sending', 'sent', 'delivered', 'read', 'failed', 'bounced', 'canceled', 'received')",
      name: "messages_status_check"

    # Lead e conta podem sumir sem apagar o histórico de mensagens do contato: os modelos zeram a coluna
    # (dependent: :nullify) antes de excluir; a FK composta garante a mesma organização.
    %i[conversations messages].each do |table|
      add_foreign_key table, :leads, column: %i[organization_id lead_id], primary_key: %i[organization_id id]
      add_foreign_key table, :channel_accounts, column: %i[organization_id channel_account_id],
        primary_key: %i[organization_id id]
    end
  end
end
