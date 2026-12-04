class CreateInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :invitations, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.citext :email, null: false
      t.uuid :role_id, null: false
      t.references :invited_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :accepted_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :token_digest, null: false
      t.datetime :expires_at, null: false
      t.datetime :accepted_at
      t.datetime :revoked_at
      t.timestamps
    end
    add_index :invitations, :token_digest, unique: true
    add_index :invitations, %i[organization_id email], unique: true,
      where: "accepted_at IS NULL AND revoked_at IS NULL", name: "index_invitations_pending_unique"
    add_index :invitations, %i[organization_id created_at]
    add_foreign_key :invitations, :roles, column: %i[organization_id role_id], primary_key: %i[organization_id id]
  end
end
