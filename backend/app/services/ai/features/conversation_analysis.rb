module Ai
  module Features
    # Análise de uma conversa: intenção, sentimento, objeções. Com "pediu_para_sair", a tela leva ao
    # consentimento do contato; o descadastro continua manual.
    class ConversationAnalysis < Base
      INTENTS = %w[interessado pediu_informacao objecao sem_interesse pediu_para_sair fora_do_escritorio outro].freeze

      class << self
        def subject = :conversation
        def build_context(context, conversation, _params) = Context::ConversationSnapshot.call(context, conversation)

        def schema
          object("intencao" => choice(INTENTS), "sentimento" => choice(%w[positivo neutro negativo]),
            "objecoes" => texts(5, 200), "resumo" => text(600), "proximo_passo" => text(300))
        end

        def instructions
          <<~TEXT
            Recurso: análise da conversa. Leia as mensagens (a primeira da lista é a mais recente) e diga o que o contato quer.
            - intencao: a da última mensagem recebida: "interessado", "pediu_informacao", "objecao", "sem_interesse", "pediu_para_sair" (pediu para não receber mais mensagens), "fora_do_escritorio" (resposta automática) ou "outro".
            - sentimento: "positivo", "neutro" ou "negativo".
            - objecoes: até 5 objeções levantadas pelo contato (até 200 caracteres cada); lista vazia se não houver.
            - resumo: até 600 caracteres sobre a conversa.
            - proximo_passo: até 300 caracteres, o que o SDR deveria fazer agora.
          TEXT
        end
      end
    end
  end
end
