class CreateRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :roles, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :key, null: false
      t.string :name, null: false
      t.string :description
      t.string :permissions, array: true, null: false, default: []
      t.boolean :system, null: false, default: false
      t.timestamps
    end
    add_index :roles, %i[organization_id key], unique: true
    # Alvo das chaves estrangeiras compostas (garante que a função é da mesma organização).
    add_index :roles, %i[organization_id id], unique: true
  end
end
