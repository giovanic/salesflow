module Ai
  module Features
    # Sugestão de resposta na caixa de entrada. "Usar" só preenche a caixa de resposta; o envio é o de sempre.
    # WhatsApp fora da janela de 24 h só aceita modelo aprovado, então não há sugestão de texto livre.
    class ReplyDraft < Base
      class << self
        def subject = :conversation
        def permitted_params = %w[tom instrucao]

        def validate_params!(params)
          params = super
          invalid!("Tom inválido: use formal, neutro ou informal") if params["tom"] && !Prompt::TONES.key?(params["tom"])
          params
        end

        def authorize!(context, conversation)
          super
          raise Pundit::NotAuthorizedError unless ConversationPolicy.new(context, conversation).status?
          return unless conversation.channel == "whatsapp" && !conversation.whatsapp_window_open?

          raise ApplicationError::BusinessRule.new("Fora da janela de 24 h do WhatsApp, só é possível responder com modelo aprovado",
            code: "whatsapp_window_closed")
        end

        def build_context(context, conversation, _params) = Context::ConversationSnapshot.call(context, conversation)

        def schema = object("assunto" => text(150, null: true), "corpo" => text(3000))

        def instructions
          <<~TEXT
            Recurso: sugestão de resposta. Escreva a resposta do SDR à última mensagem recebida (a primeira da lista é a mais recente), em nome de quem está atendendo.
            - assunto: no e-mail, "Re: " seguido do assunto da conversa (até 150 caracteres); no WhatsApp, null.
            - corpo: até 3000 caracteres; no WhatsApp, curto e sem formatação de e-mail. Sem assinatura com contatos e sem links inventados.
            Responda ao que o contato disse, proponha um próximo passo concreto e siga o tom pedido.
          TEXT
        end
      end
    end
  end
end
