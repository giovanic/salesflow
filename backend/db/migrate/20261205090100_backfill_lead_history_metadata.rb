# Eventos de mudança de etapa gravados antes da Sprint 3 não têm `metadata.to_kind`, que os
# indicadores usam para contar conversões. Preenche pelo nome da etapa de destino, quando ele casa com
# exatamente uma etapa da organização. O dono no momento (`owner_id`) não é conhecido e fica sem valor:
# esses eventos não contam para ninguém nos indicadores por pessoa.
class BackfillLeadHistoryMetadata < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE history_events
      SET metadata = history_events.metadata || jsonb_build_object('to_kind', stages.kind)
      FROM (
        SELECT organization_id, lower(name) AS name, MIN(kind) AS kind
        FROM pipeline_stages GROUP BY organization_id, lower(name) HAVING COUNT(*) = 1
      ) AS stages
      WHERE history_events.subject_type = 'Lead'
        AND history_events.action = 'stage_changed'
        AND NOT (history_events.metadata ? 'to_kind')
        AND stages.organization_id = history_events.organization_id
        AND stages.name = lower(history_events.changeset -> 'stage' ->> 1)
    SQL
  end

  # Dados derivados: desfazer não precisa apagar nada.
  def down; end
end
