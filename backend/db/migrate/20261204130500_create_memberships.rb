class CreateMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :memberships, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.uuid :role_id, null: false
      t.references :invited_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :status, null: false, default: "active"
      t.timestamps
    end
    add_index :memberships, %i[organization_id user_id], unique: true
    add_index :memberships, %i[organization_id role_id]
    add_foreign_key :memberships, :roles, column: %i[organization_id role_id], primary_key: %i[organization_id id]
    add_check_constraint :memberships, "status IN ('active', 'suspended')", name: "memberships_status_check"
  end
end
