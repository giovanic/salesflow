class CreateTeams < ActiveRecord::Migration[8.1]
  def change
    create_table :teams, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.text :description
      t.references :manager, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.boolean :auto_assign, null: false, default: false
      # Ponteiro do rodízio: último usuário que recebeu um lead (sem FK; pode apontar para quem saiu).
      t.uuid :last_assigned_user_id
      t.timestamps
    end
    add_index :teams, %i[organization_id id], unique: true
    add_index :teams, "organization_id, lower(name)", unique: true, name: "index_teams_on_org_and_name"

    create_table :team_memberships, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :team_id, null: false
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.boolean :receives_leads, null: false, default: true
      t.timestamps
    end
    add_index :team_memberships, %i[organization_id id], unique: true
    # Uma equipe por pessoa em cada organização.
    add_index :team_memberships, %i[organization_id user_id], unique: true
    add_index :team_memberships, %i[organization_id team_id]
    add_foreign_key :team_memberships, :teams, column: %i[organization_id team_id],
      primary_key: %i[organization_id id], on_delete: :cascade

    add_reference :organizations, :default_team, type: :uuid, index: false,
      foreign_key: { to_table: :teams, on_delete: :nullify }
  end
end
