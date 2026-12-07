class CreateChannelAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :channel_accounts, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :channel, null: false
      t.string :provider, null: false
      t.string :name, null: false
      t.references :user, type: :uuid, foreign_key: { on_delete: :nullify }, index: false
      t.boolean :default, null: false, default: false
      t.string :status, null: false, default: "active"
      t.string :status_message
      t.integer :daily_limit, null: false, default: 200
      t.jsonb :settings, null: false, default: {}
      t.text :credentials
      t.string :webhook_token, null: false
      t.string :verify_token, null: false
      t.bigint :imap_last_uid
      t.datetime :last_checked_at
      t.timestamps
    end
    add_index :channel_accounts, %i[organization_id id], unique: true
    add_index :channel_accounts, %i[organization_id channel status]
    add_index :channel_accounts, %i[organization_id channel], unique: true, where: '"default"',
      name: "index_channel_accounts_one_default_per_channel"
    add_index :channel_accounts, %i[organization_id channel user_id], unique: true, where: "user_id IS NOT NULL",
      name: "index_channel_accounts_one_per_user_and_channel"
    add_index :channel_accounts, :webhook_token, unique: true
    add_check_constraint :channel_accounts, "channel IN ('email', 'whatsapp')", name: "channel_accounts_channel_check"
    add_check_constraint :channel_accounts, "provider IN ('smtp_imap', 'whatsapp_cloud', 'sandbox')",
      name: "channel_accounts_provider_check"
    add_check_constraint :channel_accounts, "status IN ('active', 'error', 'disabled')",
      name: "channel_accounts_status_check"
    add_check_constraint :channel_accounts, "daily_limit BETWEEN 1 AND 10000", name: "channel_accounts_daily_limit_check"
  end
end
