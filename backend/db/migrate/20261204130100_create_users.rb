class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users, id: :uuid do |t|
      t.string :name, null: false
      t.citext :email, null: false
      t.string :password_digest, null: false
      t.boolean :platform_admin, null: false, default: false
      t.string :locale, null: false, default: "pt-BR"
      t.datetime :last_sign_in_at
      t.timestamps
    end
    add_index :users, :email, unique: true
  end
end
