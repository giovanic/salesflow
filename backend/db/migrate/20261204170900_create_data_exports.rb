class CreateDataExports < ActiveRecord::Migration[8.1]
  def change
    create_table :data_exports, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, type: :uuid, foreign_key: { on_delete: :nullify }, index: false
      t.string :resource, null: false
      t.string :status, null: false, default: "queued"
      t.jsonb :filters, null: false, default: {}
      t.integer :row_count
      t.string :error_message
      t.datetime :finished_at
      t.datetime :expires_at
      t.timestamps
    end
    add_index :data_exports, %i[organization_id user_id created_at]
    add_check_constraint :data_exports, "resource IN ('companies', 'contacts', 'leads')", name: "data_exports_resource_check"
    add_check_constraint :data_exports, "status IN ('queued', 'processing', 'completed', 'failed')",
      name: "data_exports_status_check"
  end
end
