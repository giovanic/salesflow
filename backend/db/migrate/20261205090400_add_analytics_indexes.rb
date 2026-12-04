# Índices das consultas de indicadores (Analytics::Counter e Summary): sem eles, contar atividades e
# eventos de etapa num período lia as tabelas inteiras (medido com EXPLAIN e 5 mil linhas).
class AddAnalyticsIndexes < ActiveRecord::Migration[8.1]
  def change
    add_index :activities, %i[organization_id occurred_at user_id], name: "index_activities_on_org_occurred_user"
    add_index :activities, %i[organization_id completed_at user_id], where: "kind = 'task' AND completed_at IS NOT NULL",
      name: "index_activities_on_org_completed_tasks"
    add_index :history_events, %i[organization_id action created_at], where: "subject_type = 'Lead'",
      name: "index_history_events_on_lead_action_created"
  end
end
