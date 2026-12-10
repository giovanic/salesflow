module Ai
  module Features
    # Rascunho do e-mail de um passo de cadência (modelo com variáveis, sem dados de lead). "Usar" preenche o
    # diálogo do passo; salvar valida as variáveis como sempre.
    class CadenceStepDraft < Base
      class << self
        def subject = :cadence
        def permitted_params = %w[posicao tom instrucao]

        def validate_params!(params)
          params = super
          if params.key?("posicao")
            position = Integer(params["posicao"], exception: false)
            invalid!("Posição inválida") unless position&.between?(1, 100)
            params["posicao"] = position
          end
          invalid!("Tom inválido: use formal, neutro ou informal") if params["tom"] && !Prompt::TONES.key?(params["tom"])
          params
        end

        # Cadência não tem escopo por pessoa: quem pode editar cadências vê todas da organização.
        def find_record(_context, id) = Cadence.find(id)

        def authorize!(context, cadence)
          super
          raise Pundit::NotAuthorizedError unless CadencePolicy.new(context, cadence).update?
        end

        def build_context(_context, cadence, params) = Context::CadenceSnapshot.call(cadence, params["posicao"])

        def schema = object("assunto" => text(150), "corpo" => text(3000))

        def output_errors(output, _cadence)
          unknown = Cadences::Template.unknown_variables("#{output['assunto']} #{output['corpo']}")
          unknown.map { |name| "corpo: variável desconhecida {{#{name}}}" }
        end

        def instructions
          <<~TEXT
            Recurso: rascunho do e-mail de um passo de cadência de prospecção. O texto é um modelo que vai para muitos leads.
            - assunto: até 150 caracteres.
            - corpo: até 3000 caracteres, em texto simples, curto e com uma pergunta ou chamada clara no fim.
            Use só as variáveis da lista "variaveis", exatamente como escritas (por exemplo {{contato.primeiro_nome}}); não use nenhuma outra.
            Leve em conta os passos anteriores para não repetir o mesmo argumento, e termine com {{remetente.assinatura}}.
          TEXT
        end
      end
    end
  end
end
