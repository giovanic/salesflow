class CreateOrganizations < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations, id: :uuid do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.string :status, null: false, default: "active"
      t.string :document
      t.string :segment
      t.string :company_size
      t.string :timezone, null: false, default: "America/Sao_Paulo"
      t.string :locale, null: false, default: "pt-BR"
      t.jsonb :settings, null: false, default: {}
      t.datetime :onboarding_completed_at
      t.timestamps
    end
    add_index :organizations, :slug, unique: true
    add_check_constraint :organizations, "status IN ('active', 'suspended')", name: "organizations_status_check"
  end
end
