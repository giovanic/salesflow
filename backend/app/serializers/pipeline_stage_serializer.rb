class PipelineStageSerializer < ApplicationSerializer
  def self.ref(stage) = stage && { id: stage.id, name: stage.name, kind: stage.kind, color: stage.color }

  def as_json
    stats = context[:stats]&.fetch(record.id, nil)
    {
      id: record.id, name: record.name, kind: record.kind, color: record.color, position: record.position,
      leads_count: stats && stats[:count], estimated_value: stats && stats[:value]
    }.compact
  end
end
