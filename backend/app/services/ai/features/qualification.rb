module Ai
  module Features
    # Qualificação do lead por orçamento, autoridade, necessidade e prazo, com a evidência de cada critério.
    class Qualification < Base
      CRITERIA = %w[orcamento autoridade necessidade prazo].freeze

      class << self
        def build_context(context, lead, _params) = Context::LeadSnapshot.call(context, lead)

        def schema
          criterion = object("criterio" => choice(CRITERIA), "situacao" => choice(%w[atende parcial nao_atende desconhecido]),
            "evidencia" => text(300))
          object("criterios" => list(4, criterion), "nota" => { "type" => "integer", "minimum" => 0, "maximum" => 100 },
            "resumo" => text(600), "perguntas" => texts(5, 200))
        end

        def output_errors(output, _lead)
          given = Array(output["criterios"]).map { |item| item["criterio"] }
          given.sort == CRITERIA.sort ? [] : [ "criterios: precisa ter cada critério uma vez" ]
        end

        def instructions
          <<~TEXT
            Recurso: qualificação (orçamento, autoridade, necessidade e prazo). Avalie o lead só com o que está nos dados.
            - criterios: exatamente um item para cada critério, nesta ordem: orcamento, autoridade, necessidade, prazo.
              situacao: "atende", "parcial", "nao_atende" ou "desconhecido" (sem evidência nos dados, use "desconhecido").
              evidencia: até 300 caracteres, citando o trecho ou o fato que sustenta a avaliação.
            - nota: de 0 a 100, o quanto o lead está qualificado.
            - resumo: até 600 caracteres.
            - perguntas: até 5 perguntas para o SDR descobrir o que falta (até 200 caracteres cada).
          TEXT
        end
      end
    end
  end
end
