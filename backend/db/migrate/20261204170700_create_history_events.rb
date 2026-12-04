# Histórico de cada registro do CRM (criação, alterações, mudança de etapa, responsável, tags).
# Diferente da auditoria: é visível a quem pode ver o registro. Imutável.
class CreateHistoryEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :history_events, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :subject_type, null: false
      t.uuid :subject_id, null: false
      t.string :action, null: false
      t.jsonb :changeset, null: false, default: {}
      t.jsonb :metadata, null: false, default: {}
      t.references :actor, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.datetime :created_at, null: false
    end
    add_index :history_events, %i[organization_id subject_type subject_id created_at],
      name: "index_history_events_on_subject"
  end
end
