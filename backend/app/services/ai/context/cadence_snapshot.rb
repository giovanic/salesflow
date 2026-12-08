module Ai
  module Context
    # Cadência para o rascunho de um passo de e-mail: nome, descrição, passos anteriores e variáveis aceitas.
    # Nenhum dado de lead.
    class CadenceSnapshot
      def self.call(cadence, position)
        steps = cadence.steps.to_a
        position = (position.presence || steps.size + 1).to_i
        {
          "cadencia" => { "nome" => cadence.name, "descricao" => Scrub.text(cadence.description, 1000) },
          "posicao" => position,
          "passos_anteriores" => steps.select { |step| step.position < position }.map do |step|
            { "posicao" => step.position, "canal" => step.kind, "espera_dias" => (step.wait_minutes / 1440.0).round(1),
              "assunto" => step.subject, "corpo" => step.body.to_s.truncate(1500) }
          end,
          "variaveis" => Cadences::Template::VARIABLES.map { |name| "{{#{name}}}" }
        }
      end
    end
  end
end
