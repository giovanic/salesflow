module Crm
  class LeadsQuery < BaseQuery
    FILTERS = %i[q tag_id pipeline_stage_id owner_id status company_id contact_id source sort].freeze
    SORTS = {
      "recent" => { created_at: :desc, id: :desc },
      "stage_changed" => { stage_changed_at: :desc, id: :desc },
      "last_activity" => Arel.sql("leads.last_activity_at ASC NULLS FIRST, leads.id ASC")
    }.freeze

    def call
      scope = @scope
      scope = scope.search(filters[:q]) if filters[:q]
      scope = scope.tagged_with(filters[:tag_id]) if filters[:tag_id]
      scope = where_id(scope, :pipeline_stage_id, filters[:pipeline_stage_id]) if filters[:pipeline_stage_id]
      scope = scope.with_status(filters[:status]) if PipelineStage::KINDS.include?(filters[:status])
      scope = where_id(scope, :company_id, filters[:company_id]) if filters[:company_id]
      scope = where_id(scope, :contact_id, filters[:contact_id]) if filters[:contact_id]
      scope = scope.where(source: filters[:source]) if filters[:source]
      scope = filter_owner(scope) if filters[:owner_id]
      sorted(scope)
    end

    private

    # owner_id: "me" (quem consulta), "none" (sem responsável) ou o id de um usuário.
    def filter_owner(scope)
      case filters[:owner_id]
      when "me" then scope.where(owner_id: @user&.id)
      when "none" then scope.where(owner_id: nil)
      else where_id(scope, :owner_id, filters[:owner_id])
      end
    end
  end
end
