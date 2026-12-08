# Contexto `summaries` ({ campaign_id => resumo }, de Campaigns::Stats.summaries): inclui `summary`.
class CampaignSerializer < ApplicationSerializer
  def as_json
    json = {
      id: record.id, name: record.name, description: record.description, status: record.status,
      cadence: { id: record.cadence.id, name: record.cadence.name, status: record.cadence.status,
                 steps_count: record.cadence.steps.size },
      owner: record.owner && { id: record.owner.id, name: record.owner.name },
      started_at: time(record.started_at), finished_at: time(record.finished_at),
      created_at: time(record.created_at), updated_at: time(record.updated_at)
    }
    json[:summary] = context[:summaries][record.id] if context[:summaries]
    json
  end
end
