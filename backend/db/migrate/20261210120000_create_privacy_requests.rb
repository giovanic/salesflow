class CreatePrivacyRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :privacy_requests, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :kind, null: false
      t.string :status, null: false, default: "open"
      t.string :subject_name, null: false
      t.string :subject_email
      t.string :subject_phone
      t.datetime :received_at, null: false
      t.string :received_via, null: false, default: "email"
      t.date :due_on, null: false
      t.datetime :identity_verified_at
      t.references :identity_verified_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.uuid :contact_ids, array: true, null: false, default: []
      t.text :notes
      t.text :response
      t.text :rejection_reason
      t.datetime :completed_at
      t.references :completed_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.datetime :report_expires_at
      t.timestamps
    end
    add_index :privacy_requests, %i[organization_id id], unique: true
    add_index :privacy_requests, %i[organization_id status due_on]
    add_index :privacy_requests, %i[organization_id kind]
    add_index :privacy_requests, %i[organization_id completed_at]
    add_check_constraint :privacy_requests, "kind IN ('access', 'information', 'correction', 'deletion', 'opposition')",
      name: "privacy_requests_kind_check"
    add_check_constraint :privacy_requests, "status IN ('open', 'in_progress', 'completed', 'rejected')",
      name: "privacy_requests_status_check"
    add_check_constraint :privacy_requests, "received_via IN ('email', 'phone', 'form', 'other')",
      name: "privacy_requests_received_via_check"
  end
end
