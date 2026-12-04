module Crm
  # Filtros e ordenação das listagens do CRM. Os mesmos filtros servem à exportação, por isso
  # recebem um hash simples (e não ActionController::Parameters).
  class BaseQuery
    def self.call(scope, filters, **) = new(scope, filters, **).call

    def self.permitted(params)
      hash = params.respond_to?(:permit) ? params.permit(*self::FILTERS).to_h : params.to_h
      hash.with_indifferent_access.slice(*self::FILTERS).compact_blank
    end

    def initialize(scope, filters, user: nil)
      @scope = scope
      @filters = self.class.permitted(filters)
      @user = user
    end

    private

    attr_reader :filters

    UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

    # Id malformado não pode virar "IS NULL" (o tipo uuid converte texto inválido em nil).
    def where_id(scope, column, value)
      value.to_s.match?(UUID) ? scope.where(column => value) : scope.none
    end

    def sorted(scope) = scope.order(self.class::SORTS.fetch(filters[:sort], self.class::SORTS.values.first))
  end
end
