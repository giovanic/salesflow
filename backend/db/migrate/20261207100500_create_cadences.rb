class CreateCadences < ActiveRecord::Migration[8.1]
  def change
    create_table :cadences, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.text :description
      t.string :status, null: false, default: "draft"
      # Janela de envio no fuso da organização: dias da semana (0 = domingo) e minutos do dia [início, fim).
      t.integer :send_days, array: true, null: false, default: [ 1, 2, 3, 4, 5 ]
      t.integer :send_start_minute, null: false, default: 540
      t.integer :send_end_minute, null: false, default: 1080
      t.boolean :stop_on_meeting, null: false, default: true
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.timestamps
    end
    add_index :cadences, %i[organization_id id], unique: true
    add_index :cadences, %i[organization_id status]
    add_check_constraint :cadences, "status IN ('draft', 'active', 'archived')", name: "cadences_status_check"
    add_check_constraint :cadences, "send_start_minute >= 0 AND send_end_minute <= 1440 AND send_start_minute < send_end_minute",
      name: "cadences_send_window_check"

    create_table :cadence_steps, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :cadence_id, null: false
      t.integer :position, null: false
      t.string :kind, null: false
      t.integer :wait_minutes, null: false, default: 0
      t.string :subject
      t.text :body
      t.string :template_name
      t.string :template_language
      t.jsonb :template_params, null: false, default: []
      t.boolean :reply_in_thread, null: false, default: false
      t.timestamps
    end
    add_index :cadence_steps, %i[organization_id id], unique: true
    # Diferida: reordenar troca posições dentro da mesma transação.
    add_unique_constraint :cadence_steps, %i[cadence_id position], deferrable: :deferred,
      name: "cadence_steps_cadence_position_unique"
    add_foreign_key :cadence_steps, :cadences, column: %i[organization_id cadence_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_check_constraint :cadence_steps, "kind IN ('email', 'whatsapp', 'call', 'task')", name: "cadence_steps_kind_check"
    add_check_constraint :cadence_steps, "wait_minutes BETWEEN 0 AND 86400", name: "cadence_steps_wait_check"
  end
end
