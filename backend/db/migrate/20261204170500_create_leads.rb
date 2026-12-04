class CreateLeads < ActiveRecord::Migration[8.1]
  def change
    create_table :leads, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :contact_id
      t.uuid :company_id
      t.uuid :pipeline_stage_id, null: false
      t.references :owner, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.string :source
      t.decimal :estimated_value, precision: 14, scale: 2
      t.string :lost_reason
      t.text :notes
      t.datetime :stage_changed_at, null: false
      t.datetime :last_activity_at
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.timestamps
    end
    add_index :leads, %i[organization_id id], unique: true
    add_index :leads, %i[organization_id pipeline_stage_id stage_changed_at]
    add_index :leads, %i[organization_id owner_id]
    add_index :leads, %i[organization_id contact_id]
    add_index :leads, %i[organization_id company_id]
    add_index :leads, %i[organization_id created_at]
    add_foreign_key :leads, :contacts, column: %i[organization_id contact_id], primary_key: %i[organization_id id]
    add_foreign_key :leads, :companies, column: %i[organization_id company_id], primary_key: %i[organization_id id]
    add_foreign_key :leads, :pipeline_stages, column: %i[organization_id pipeline_stage_id],
      primary_key: %i[organization_id id]
    add_check_constraint :leads, "contact_id IS NOT NULL OR company_id IS NOT NULL", name: "leads_subject_check"
    add_check_constraint :leads, "estimated_value IS NULL OR estimated_value >= 0", name: "leads_estimated_value_check"
  end
end
