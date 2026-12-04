class CreateDataImports < ActiveRecord::Migration[8.1]
  def change
    create_table :data_imports, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, type: :uuid, foreign_key: { on_delete: :nullify }, index: false
      t.string :kind, null: false
      t.string :status, null: false, default: "pending"
      t.string :filename, null: false
      t.jsonb :headers, null: false, default: []
      # Campo de destino de cada coluna do arquivo, na ordem das colunas (nil = ignorar).
      t.jsonb :mapping, null: false, default: []
      t.jsonb :options, null: false, default: {}
      t.integer :total_rows, null: false, default: 0
      t.integer :processed_rows, null: false, default: 0
      t.integer :created_count, null: false, default: 0
      t.integer :updated_count, null: false, default: 0
      t.integer :skipped_count, null: false, default: 0
      t.integer :failed_count, null: false, default: 0
      t.jsonb :row_errors, null: false, default: []
      t.string :error_message
      t.string :idempotency_key
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end
    add_index :data_imports, %i[organization_id created_at]
    add_index :data_imports, %i[organization_id idempotency_key], unique: true, where: "idempotency_key IS NOT NULL"
    add_check_constraint :data_imports, "kind IN ('companies', 'contacts', 'leads')", name: "data_imports_kind_check"
    add_check_constraint :data_imports, "status IN ('pending', 'queued', 'processing', 'completed', 'failed')",
      name: "data_imports_status_check"
  end
end
