class LeadSerializer < ApplicationSerializer
  # Contexto `policy_context` (o pundit_user): quando presente, inclui `can_edit`.
  def as_json
    json = {
      id: record.id, name: record.display_name, status: record.status,
      contact: ContactSerializer.ref(record.contact), company: CompanySerializer.ref(record.company),
      stage: PipelineStageSerializer.ref(record.pipeline_stage),
      owner: record.owner && { id: record.owner.id, name: record.owner.name },
      source: record.source, estimated_value: record.estimated_value&.to_f, lost_reason: record.lost_reason,
      notes: record.notes, tags: TagSerializer.refs(record.tags),
      stage_changed_at: time(record.stage_changed_at), last_activity_at: time(record.last_activity_at),
      created_at: time(record.created_at), updated_at: time(record.updated_at)
    }
    json[:can_edit] = LeadPolicy.new(context[:policy_context], record).update? if context[:policy_context]
    json
  end
end
