module Ai
  module Features
    # Próxima ação sugerida para o lead. A tela transforma a sugestão no diálogo que já existe (ligação, tarefa,
    # reunião, mover etapa, descarte); nada acontece sem a pessoa salvar o diálogo.
    class NextAction < Base
      ACTIONS = %w[call email whatsapp meeting task move_stage discard wait].freeze

      class << self
        def build_context(context, lead, _params) = Context::LeadSnapshot.call(context, lead)

        def schema
          object("acao" => choice(ACTIONS), "titulo" => text(150), "motivo" => text(400),
            "quando" => choice(%w[hoje amanha esta_semana]), "rascunho" => text(3000, null: true),
            "etapa_sugerida" => text(80, null: true))
        end

        def output_errors(output, _lead)
          stage = output["etapa_sugerida"]
          return [ "etapa_sugerida: obrigatória para move_stage" ] if output["acao"] == "move_stage" && stage.blank?
          return [] if stage.blank? || PipelineStage.exists?(name: stage)

          [ "etapa_sugerida: etapa inexistente" ]
        end

        def instructions
          <<~TEXT
            Recurso: próxima ação. Sugira UMA ação concreta para o SDR fazer com este lead agora, com base no histórico.
            - acao: "call" (ligar), "email", "whatsapp", "meeting" (agendar reunião), "task" (tarefa interna), "move_stage" (mudar de etapa), "discard" (descartar o lead) ou "wait" (aguardar).
            - titulo: até 150 caracteres, no imperativo ("Ligar para Ana e confirmar o orçamento").
            - motivo: até 400 caracteres, citando o que no histórico leva a essa ação.
            - quando: "hoje", "amanha" ou "esta_semana".
            - rascunho: para "email" ou "whatsapp", o texto da mensagem (até 3000 caracteres); nos outros casos, null.
            - etapa_sugerida: para "move_stage", o nome exato de uma etapa da lista "etapas"; nos outros casos, null.
            Prefira responder um contato que escreveu por último. Só sugira "discard" quando o histórico mostrar falta de interesse clara.
          TEXT
        end
      end
    end
  end
end
