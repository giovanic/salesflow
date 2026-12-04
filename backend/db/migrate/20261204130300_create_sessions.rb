class CreateSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :sessions, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.references :current_organization, type: :uuid, foreign_key: { to_table: :organizations, on_delete: :nullify }
      t.string :ip_address
      t.string :user_agent
      t.datetime :last_active_at, null: false
      t.datetime :expires_at, null: false
      t.timestamps
    end
    add_index :sessions, :expires_at
  end
end
