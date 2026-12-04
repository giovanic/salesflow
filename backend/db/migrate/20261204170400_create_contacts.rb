class CreateContacts < ActiveRecord::Migration[8.1]
  def change
    create_table :contacts, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :company_id
      t.string :name, null: false
      t.citext :email
      t.string :phone
      t.string :job_title
      t.string :linkedin_url
      t.text :notes
      t.string :source
      # LGPD: base legal do tratamento dos dados desta pessoa (art. 7º).
      t.string :legal_basis, null: false
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.timestamps
    end
    add_index :contacts, %i[organization_id id], unique: true
    add_index :contacts, %i[organization_id email], unique: true, where: "email IS NOT NULL"
    add_index :contacts, %i[organization_id company_id]
    add_index :contacts, %i[organization_id created_at]
    add_index :contacts, :name, using: :gin, opclass: :gin_trgm_ops, name: "index_contacts_on_name_trgm"
    # A empresa precisa ser da mesma organização. Excluir a empresa desvincula os contatos (aplicação).
    add_foreign_key :contacts, :companies, column: %i[organization_id company_id], primary_key: %i[organization_id id]
    add_check_constraint :contacts,
      "legal_basis IN ('legitimate_interest', 'consent', 'contract', 'legal_obligation')",
      name: "contacts_legal_basis_check"
  end
end
