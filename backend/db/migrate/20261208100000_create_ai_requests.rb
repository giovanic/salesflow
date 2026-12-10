# Pedidos ao AI Copilot (Sprint 5). Cada pedido guarda o resultado validado e o consumo; o prompt não é gravado
# (carrega dados pessoais). Excluir o lead, a conversa, a reunião ou a cadência apaga o que a IA disse sobre eles.
class CreateAiRequests < ActiveRecord::Migration[8.1]
  FEATURES = %w[lead_summary next_action qualification conversation_analysis reply_draft cadence_step_draft
                meeting_prep team_insights].freeze

  def change
    create_table :ai_requests, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, type: :uuid, foreign_key: { on_delete: :nullify }, index: false
      t.string :feature, null: false
      t.uuid :lead_id
      t.uuid :conversation_id
      t.uuid :meeting_id
      t.uuid :cadence_id
      t.jsonb :params, null: false, default: {}
      t.string :status, null: false, default: "pending"
      t.string :input_digest
      t.jsonb :result
      t.string :error_code
      t.string :provider, null: false
      t.string :model, null: false
      t.integer :input_tokens, null: false, default: 0
      t.integer :output_tokens, null: false, default: 0
      t.integer :cache_read_tokens, null: false, default: 0
      t.bigint :cost_micros, null: false, default: 0
      t.bigint :reserved_micros, null: false, default: 0
      t.integer :latency_ms
      t.uuid :reused_from_id
      t.string :feedback
      t.text :feedback_comment
      t.datetime :feedback_at
      t.datetime :applied_at
      t.string :applied_action
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end
    add_index :ai_requests, %i[organization_id id], unique: true
    add_index :ai_requests, %i[organization_id created_at]
    add_index :ai_requests, %i[organization_id user_id created_at]
    add_index :ai_requests, %i[organization_id lead_id], where: "lead_id IS NOT NULL"
    add_index :ai_requests, %i[organization_id conversation_id], where: "conversation_id IS NOT NULL"
    add_index :ai_requests, %i[organization_id meeting_id], where: "meeting_id IS NOT NULL"
    add_index :ai_requests, %i[organization_id cadence_id], where: "cadence_id IS NOT NULL"
    add_index :ai_requests, %i[organization_id status created_at], where: "status IN ('pending', 'running')",
      name: "index_ai_requests_open"
    add_index :ai_requests, %i[organization_id user_id feature input_digest created_at], name: "index_ai_requests_reuse"

    { leads: :lead_id, conversations: :conversation_id, meetings: :meeting_id, cadences: :cadence_id }.each do |table, column|
      add_foreign_key :ai_requests, table, column: [ :organization_id, column ], primary_key: %i[organization_id id],
        on_delete: :cascade
    end
    add_foreign_key :ai_requests, :ai_requests, column: %i[organization_id reused_from_id],
      primary_key: %i[organization_id id], on_delete: :nullify

    add_check_constraint :ai_requests, "feature IN (#{FEATURES.map { |f| "'#{f}'" }.join(', ')})", name: "ai_requests_feature_check"
    add_check_constraint :ai_requests, "status IN ('pending', 'running', 'succeeded', 'failed', 'refused')",
      name: "ai_requests_status_check"
    add_check_constraint :ai_requests, "feedback IS NULL OR feedback IN ('useful', 'not_useful')", name: "ai_requests_feedback_check"
    add_check_constraint :ai_requests, "cost_micros >= 0 AND reserved_micros >= 0", name: "ai_requests_costs_check"
  end
end
