class CreateActivities < ActiveRecord::Migration[8.1]
  def change
    create_table :activities, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :kind, null: false
      t.string :subject, null: false
      t.text :body
      t.string :outcome
      t.uuid :lead_id
      t.uuid :contact_id
      t.uuid :company_id
      t.references :user, type: :uuid, foreign_key: { on_delete: :nullify }, index: false
      t.datetime :occurred_at, null: false
      t.datetime :due_at
      t.datetime :completed_at
      t.timestamps
    end
    add_index :activities, %i[organization_id lead_id occurred_at]
    add_index :activities, %i[organization_id contact_id occurred_at]
    add_index :activities, %i[organization_id company_id occurred_at]
    add_index :activities, %i[organization_id user_id due_at], where: "kind = 'task' AND completed_at IS NULL",
      name: "index_activities_on_open_tasks"
    # Excluir lead, contato ou empresa remove as atividades ligadas a eles.
    add_foreign_key :activities, :leads, column: %i[organization_id lead_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_foreign_key :activities, :contacts, column: %i[organization_id contact_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_foreign_key :activities, :companies, column: %i[organization_id company_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_check_constraint :activities, "kind IN ('note', 'call', 'email', 'meeting', 'whatsapp', 'task')",
      name: "activities_kind_check"
    add_check_constraint :activities, "lead_id IS NOT NULL OR contact_id IS NOT NULL OR company_id IS NOT NULL",
      name: "activities_subject_check"
  end
end
