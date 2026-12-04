module Imports
  # Mapeamento completo e base legal (quando a importação cria contatos) antes de pré-visualizar e iniciar.
  module Readiness
    def self.validate!(import)
      missing = Fields.missing_required(import.kind, import.mapping)
      if missing.any?
        labels = missing.map { |group| group.map { Fields.for(import.kind).dig(_1, 0) }.join(" ou ") }
        raise ApplicationError.new("Mapeie a coluna de #{labels.to_sentence}", code: "validation_failed",
          details: { mapping: [ "falta #{labels.to_sentence}" ] })
      end
      return if import.kind == "companies" || Contact::LEGAL_BASES.include?(import.option(:legal_basis))

      raise ApplicationError.new("Informe a base legal (LGPD) para os contatos importados",
        code: "validation_failed", details: { legal_basis: [ "é obrigatória" ] })
    end
  end
end
