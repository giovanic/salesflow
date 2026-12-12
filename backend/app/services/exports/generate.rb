require "csv"

module Exports
  # Gera o CSV de uma exportação com os mesmos filtros e a mesma visibilidade da listagem
  # (um SDR só exporta os próprios leads). Formato pensado para o Excel em português:
  # UTF-8 com BOM e separador ";". Células que começam com = + - @ são neutralizadas
  # (injeção de fórmula em planilhas).
  class Generate < ApplicationService
    MODELS = { "companies" => Company, "contacts" => Contact, "leads" => Lead }.freeze
    QUERIES = { "companies" => Crm::CompaniesQuery, "contacts" => Crm::ContactsQuery, "leads" => Crm::LeadsQuery }.freeze
    FORMULA_PREFIX = /\A[=+\-@\t\r]/

    def initialize(export:, context:)
      @export = export
      @context = context
      @definition = Columns.for(export.resource)
    end

    def call
      count = 0
      Tempfile.create([ "export", ".csv" ], binmode: true) do |file|
        file.write("\xEF\xBB\xBF")
        csv = CSV.new(file, col_sep: ";")
        csv << @definition[:columns].map(&:first)
        scope.find_each do |record|
          csv << @definition[:columns].map { |_, value| safe(value.is_a?(Proc) ? value.call(record) : record.public_send(value)) }
          count += 1
        end
        file.rewind
        @export.file.attach(io: file, filename: @export.filename, content_type: "text/csv")
      end
      count
    end

    private

    def scope
      model = MODELS.fetch(@export.resource)
      base = Pundit.policy_scope!(@context, model)
      base = base.identified if model == Contact
      QUERIES.fetch(@export.resource).call(base, @export.filters, user: @context.user)
        .except(:order).includes(*@definition[:includes])
    end

    def safe(value)
      text = value.to_s
      text.match?(FORMULA_PREFIX) ? "'#{text}" : text
    end
  end
end
