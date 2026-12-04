module Crm
  class CompaniesQuery < BaseQuery
    FILTERS = %i[q tag_id segment state sort].freeze
    SORTS = { "name" => { name: :asc, id: :asc }, "recent" => { created_at: :desc, id: :desc } }.freeze

    def call
      scope = @scope
      scope = scope.search(filters[:q]) if filters[:q]
      scope = scope.tagged_with(filters[:tag_id]) if filters[:tag_id]
      scope = scope.where(segment: filters[:segment]) if filters[:segment]
      scope = scope.where(state: filters[:state].to_s.upcase) if filters[:state]
      sorted(scope)
    end
  end
end
