class CreateCampaigns < ActiveRecord::Migration[8.1]
  def change
    create_table :campaigns, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.text :description
      t.uuid :cadence_id, null: false
      t.string :status, null: false, default: "draft"
      t.references :owner, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.references :created_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end
    add_index :campaigns, %i[organization_id id], unique: true
    add_index :campaigns, %i[organization_id status]
    add_index :campaigns, %i[organization_id cadence_id]
    # Sem ação na exclusão: cadência usada por campanha não é excluída.
    add_foreign_key :campaigns, :cadences, column: %i[organization_id cadence_id], primary_key: %i[organization_id id]
    add_check_constraint :campaigns, "status IN ('draft', 'running', 'paused', 'finished')", name: "campaigns_status_check"

    create_table :cadence_enrollments, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :campaign_id, null: false
      t.uuid :cadence_id, null: false
      t.uuid :lead_id, null: false
      t.uuid :contact_id
      t.string :status, null: false, default: "active"
      t.string :stop_reason
      t.integer :current_position, null: false, default: 0
      t.datetime :next_run_at
      t.references :enrolled_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.references :stopped_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }, index: false
      t.datetime :stopped_at
      t.datetime :completed_at
      t.timestamps
    end
    add_index :cadence_enrollments, %i[organization_id id], unique: true
    # Uma cadência em andamento por lead, em qualquer campanha.
    add_index :cadence_enrollments, %i[organization_id lead_id], unique: true, where: "status IN ('active', 'paused')",
      name: "index_cadence_enrollments_one_running_per_lead"
    add_index :cadence_enrollments, %i[organization_id campaign_id lead_id], unique: true
    add_index :cadence_enrollments, %i[organization_id contact_id]
    add_index :cadence_enrollments, %i[status next_run_at], where: "status = 'active'"
    add_foreign_key :cadence_enrollments, :campaigns, column: %i[organization_id campaign_id],
      primary_key: %i[organization_id id], on_delete: :cascade
    add_foreign_key :cadence_enrollments, :cadences, column: %i[organization_id cadence_id], primary_key: %i[organization_id id]
    add_foreign_key :cadence_enrollments, :leads, column: %i[organization_id lead_id], primary_key: %i[organization_id id],
      on_delete: :cascade
    add_foreign_key :cadence_enrollments, :contacts, column: %i[organization_id contact_id], primary_key: %i[organization_id id]
    add_check_constraint :cadence_enrollments, "status IN ('active', 'paused', 'completed', 'stopped')",
      name: "cadence_enrollments_status_check"
    add_check_constraint :cadence_enrollments, "stop_reason IS NULL OR stop_reason IN ('replied', 'meeting_booked', " \
      "'lead_closed', 'opted_out', 'bounced', 'manual', 'campaign_finished', 'contact_missing')",
      name: "cadence_enrollments_stop_reason_check"

    create_table :cadence_step_runs, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :enrollment_id, null: false
      t.uuid :step_id, null: false
      t.string :status, null: false
      t.string :skip_reason
      t.uuid :message_id
      t.uuid :activity_id
      t.datetime :ran_at, null: false
      t.timestamps
    end
    add_index :cadence_step_runs, %i[organization_id id], unique: true
    # O passo nunca executa duas vezes para a mesma inscrição.
    add_index :cadence_step_runs, %i[enrollment_id step_id], unique: true
    add_foreign_key :cadence_step_runs, :cadence_enrollments, column: %i[organization_id enrollment_id],
      primary_key: %i[organization_id id], on_delete: :cascade
    add_foreign_key :cadence_step_runs, :cadence_steps, column: %i[organization_id step_id],
      primary_key: %i[organization_id id], on_delete: :cascade
    add_check_constraint :cadence_step_runs, "status IN ('done', 'skipped', 'failed', 'waiting')",
      name: "cadence_step_runs_status_check"

    # Tarefa criada por passo de ligação/tarefa (sem FK: a tarefa sobrevive à inscrição).
    add_column :activities, :cadence_step_run_id, :uuid
    add_index :activities, %i[organization_id cadence_step_run_id], where: "cadence_step_run_id IS NOT NULL"
  end
end
