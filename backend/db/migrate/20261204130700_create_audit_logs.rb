class CreateAuditLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_logs, id: :uuid do |t|
      t.references :organization, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :actor, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :action, null: false
      t.string :auditable_type
      t.uuid :auditable_id
      t.jsonb :changeset, null: false, default: {}
      t.jsonb :metadata, null: false, default: {}
      t.string :ip_address
      t.string :request_id
      t.datetime :created_at, null: false
    end
    add_index :audit_logs, %i[organization_id created_at]
    add_index :audit_logs, %i[auditable_type auditable_id]
  end
end
