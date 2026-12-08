module Ai
  module Context
    # Uma conversa da caixa de entrada: as 40 últimas mensagens (mais recente primeiro) e o lead, sem as
    # mensagens de outras conversas.
    class ConversationSnapshot
      MESSAGES = 40

      def self.call(context, conversation)
        {
          "conversa" => { "canal" => conversation.channel, "assunto" => Scrub.text(conversation.subject, 200),
                          "situacao" => conversation.status },
          "mensagens" => conversation.messages.order(created_at: :desc).limit(MESSAGES).map { |message| message_data(message) },
          "lead" => conversation.lead && LeadSnapshot.call(context, conversation.lead, include_messages: false)
        }
      end

      def self.message_data(message)
        { "direcao" => message.direction == "inbound" ? "recebida" : "enviada", "canal" => message.channel,
          "data" => (message.received_at || message.sent_at || message.created_at).iso8601,
          "assunto" => Scrub.text(message.subject, 200), "corpo" => Scrub.text(message.body, LeadSnapshot::MESSAGE_BODY),
          "situacao" => message.status }
      end
    end
  end
end
