class CreateMeetings < ActiveRecord::Migration[8.1]
  def change
    create_table :meetings, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :lead_id, null: false
      t.references :booked_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.references :assigned_to, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.datetime :scheduled_at, null: false
      t.integer :duration_minutes, null: false, default: 30
      t.string :location, limit: 500
      t.text :notes
      t.string :status, null: false, default: "scheduled"
      t.string :outcome
      t.string :canceled_reason
      t.datetime :status_changed_at
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.timestamps
    end
    add_index :meetings, %i[organization_id id], unique: true
    add_index :meetings, %i[organization_id scheduled_at]
    add_index :meetings, %i[organization_id assigned_to_id scheduled_at]
    add_index :meetings, %i[organization_id booked_by_id scheduled_at]
    add_index :meetings, %i[organization_id lead_id]
    add_index :meetings, %i[organization_id created_at]
    # Uma reunião agendada por lead de cada vez.
    add_index :meetings, :lead_id, unique: true, where: "status = 'scheduled'", name: "index_meetings_one_scheduled_per_lead"
    add_foreign_key :meetings, :leads, column: %i[organization_id lead_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_check_constraint :meetings, "status IN ('scheduled', 'held', 'no_show', 'canceled')", name: "meetings_status_check"
    add_check_constraint :meetings, "duration_minutes BETWEEN 5 AND 480", name: "meetings_duration_check"
  end
end
