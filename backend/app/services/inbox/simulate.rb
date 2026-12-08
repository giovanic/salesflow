module Inbox
  # Só em conta sandbox: simula o que o provedor faria, para testar o fluxo sem enviar nada de verdade.
  #   - reply: o contato responde (entra pela mesma gravação das respostas reais e interrompe a cadência);
  #   - delivered/failed: a última mensagem enviada é entregue ou falha.
  class Simulate < ApplicationService
    EVENTS = %w[reply delivered failed].freeze

    def initialize(conversation:, event:, body: nil)
      @conversation = conversation
      @event = event.to_s
      @body = body.to_s.strip.presence
    end

    def call
      raise ActiveRecord::RecordNotFound, "Simulação só em conta sandbox" unless account&.sandbox?
      raise ApplicationError::BusinessRule, "Evento desconhecido" unless EVENTS.include?(@event)

      @event == "reply" ? reply : change_status
    end

    private

    def account = @conversation.channel_account
    def email? = @conversation.channel == "email"

    def reply
      external_id = email? ? "<sim-#{SecureRandom.uuid}@sandbox.salesflow>" : "wamid.sim-#{SecureRandom.hex(8)}"
      last_sent = @conversation.messages.outbound.where.not(email_message_id: nil).order(:created_at, :id).last
      Messaging::RecordInbound.call(account: account, channel: @conversation.channel, from_address: sender_address,
        body: @body || "Resposta simulada", external_id: external_id, email_message_id: (external_id if email?),
        in_reply_to: last_sent&.email_message_id, received_at: Time.current,
        subject: (Cadences::Preview.reply_subject(last_sent&.subject || @conversation.subject) if email?))
    end

    def sender_address
      address = Privacy::Eligibility.address_for(@conversation.contact, @conversation.channel)
      raise ApplicationError::BusinessRule, "O contato não tem endereço neste canal" if address.nil?

      address
    end

    def change_status
      message = @conversation.messages.outbound.order(:created_at, :id).last
      raise ApplicationError::BusinessRule, "Nenhuma mensagem enviada nesta conversa" if message.nil?

      failed = @event == "failed"
      Messaging::ApplyStatus.call(message: message, status: @event, error_code: ("simulated" if failed),
        error_message: ("Falha simulada no sandbox" if failed))
    end
  end
end
