class CreatePrivacyTables < ActiveRecord::Migration[8.1]
  def change
    create_table :contact_consents, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :contact_id, null: false
      t.string :channel, null: false
      t.string :status, null: false
      t.string :source, null: false
      t.datetime :recorded_at, null: false
      t.references :recorded_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.timestamps
    end
    add_index :contact_consents, %i[organization_id id], unique: true
    add_index :contact_consents, %i[organization_id contact_id channel], unique: true
    add_foreign_key :contact_consents, :contacts, column: %i[organization_id contact_id],
      primary_key: %i[organization_id id], on_delete: :cascade
    add_check_constraint :contact_consents, "channel IN ('email', 'whatsapp', 'phone')", name: "contact_consents_channel_check"
    add_check_constraint :contact_consents, "status IN ('opted_in', 'opted_out')", name: "contact_consents_status_check"

    # Vale pelo endereço (e-mail em minúsculas ou telefone E.164), não pelo contato: sobrevive à exclusão
    # e à reimportação do contato.
    create_table :suppressions, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :channel, null: false
      t.string :address, null: false
      t.string :reason, null: false
      t.uuid :source_message_id
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.string :notes, limit: 500
      t.timestamps
    end
    add_index :suppressions, %i[organization_id id], unique: true
    add_index :suppressions, %i[organization_id channel address], unique: true
    add_index :suppressions, %i[organization_id created_at]
    add_check_constraint :suppressions, "channel IN ('email', 'whatsapp', 'phone')", name: "suppressions_channel_check"
    add_check_constraint :suppressions,
      "reason IN ('unsubscribed', 'bounced', 'complained', 'manual', 'whatsapp_opt_out')", name: "suppressions_reason_check"

    add_column :contacts, :phone_e164, :string
    add_index :contacts, %i[organization_id phone_e164], where: "phone_e164 IS NOT NULL"

    reversible do |direction|
      direction.up { backfill_phone_e164 }
    end
  end

  private

  # Mesma regra de Privacy::Phone.e164 (DDD brasileiro como padrão), em SQL para não depender do modelo.
  def backfill_phone_e164
    execute <<~SQL.squish
      UPDATE contacts SET phone_e164 = CASE
        WHEN phone LIKE '+%' AND length(regexp_replace(phone, '\\D', '', 'g')) >= 10
          THEN '+' || regexp_replace(phone, '\\D', '', 'g')
        WHEN length(regexp_replace(regexp_replace(phone, '\\D', '', 'g'), '^0+', '')) IN (10, 11)
          THEN '+55' || regexp_replace(regexp_replace(phone, '\\D', '', 'g'), '^0+', '')
        WHEN regexp_replace(phone, '\\D', '', 'g') ~ '^55\\d{10,11}$'
          THEN '+' || regexp_replace(phone, '\\D', '', 'g')
      END
      WHERE phone IS NOT NULL
    SQL
  end
end
