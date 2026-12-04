class CreateCompanies < ActiveRecord::Migration[8.1]
  def change
    create_table :companies, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.string :legal_name
      t.string :document
      t.citext :domain
      t.string :website
      t.string :phone
      t.string :segment
      t.string :size
      t.string :city
      t.string :state
      t.string :linkedin_url
      t.text :description
      t.string :source
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.timestamps
    end
    add_index :companies, %i[organization_id id], unique: true
    add_index :companies, %i[organization_id document], unique: true, where: "document IS NOT NULL"
    add_index :companies, %i[organization_id domain], where: "domain IS NOT NULL"
    add_index :companies, %i[organization_id created_at]
    add_index :companies, :name, using: :gin, opclass: :gin_trgm_ops, name: "index_companies_on_name_trgm"
  end
end
