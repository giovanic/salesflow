class CreateGoals < ActiveRecord::Migration[8.1]
  def change
    create_table :goals, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :metric, null: false
      t.string :period, null: false
      t.date :starts_on, null: false
      t.integer :target, null: false
      t.references :user, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :team_id
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.timestamps
    end
    add_index :goals, %i[organization_id id], unique: true
    add_index :goals, %i[organization_id period starts_on]
    add_index :goals, "organization_id, COALESCE(user_id, team_id), metric, period, starts_on", unique: true,
      name: "index_goals_unique_target_metric_period"
    add_foreign_key :goals, :teams, column: %i[organization_id team_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_check_constraint :goals, "(user_id IS NULL) <> (team_id IS NULL)", name: "goals_single_target_check"
    add_check_constraint :goals, "period IN ('week', 'month')", name: "goals_period_check"
    add_check_constraint :goals, "target > 0", name: "goals_target_check"
  end
end
