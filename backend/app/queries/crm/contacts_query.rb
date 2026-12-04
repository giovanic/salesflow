module Crm
  class ContactsQuery < BaseQuery
    FILTERS = %i[q tag_id company_id legal_basis sort].freeze
    SORTS = { "name" => { name: :asc, id: :asc }, "recent" => { created_at: :desc, id: :desc } }.freeze

    def call
      scope = @scope
      scope = scope.search(filters[:q]) if filters[:q]
      scope = scope.tagged_with(filters[:tag_id]) if filters[:tag_id]
      scope = where_id(scope, :company_id, filters[:company_id]) if filters[:company_id]
      scope = scope.where(legal_basis: filters[:legal_basis]) if filters[:legal_basis]
      sorted(scope)
    end
  end
end
