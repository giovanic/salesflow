# Registro de incidentes de segurança com dados pessoais (LGPD art. 48; Resolução CD/ANPD nº 15/2024). O convite
# passa a aceitar e-mail nulo: a retenção apaga o endereço de convites encerrados.
class CreatePrivacyIncidents < ActiveRecord::Migration[8.1]
  def up
    create_table :privacy_incidents, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :title, null: false
      t.datetime :detected_at, null: false
      t.datetime :occurred_at
      t.text :description, null: false
      t.string :data_categories, array: true, null: false, default: []
      t.integer :affected_subjects
      t.string :risk_level, null: false, default: "low"
      t.text :containment
      t.string :status, null: false, default: "open"
      t.datetime :anpd_notified_at
      t.datetime :subjects_notified_at
      t.date :notification_due_on, null: false
      t.datetime :closed_at
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.timestamps
    end
    add_index :privacy_incidents, %i[organization_id id], unique: true
    add_index :privacy_incidents, %i[organization_id status detected_at]
    add_index :privacy_incidents, %i[organization_id closed_at]
    add_check_constraint :privacy_incidents, "risk_level IN ('low', 'relevant')", name: "privacy_incidents_risk_level_check"
    add_check_constraint :privacy_incidents, "status IN ('open', 'contained', 'closed')", name: "privacy_incidents_status_check"
    change_column_null :invitations, :email, true
  end

  def down
    execute "UPDATE invitations SET email = 'removido@exemplo.invalid' WHERE email IS NULL"
    change_column_null :invitations, :email, false
    drop_table :privacy_incidents
  end
end
