module Webhooks
  # Processa um evento do WhatsApp uma única vez (reivindica pending → processing):
  #   status   → atualiza a mensagem enviada pelo wamid (sem rebaixar: lida não volta a entregue);
  #   mensagem → grava a recebida (interrompe a cadência) e trata as palavras de saída.
  # Erro: volta para pending e tenta de novo pela varredura; na 5ª tentativa, failed.
  class WhatsappProcess < ApplicationService
    OPT_OUT_WORDS = %w[sair parar stop cancelar descadastrar].freeze
    OPT_OUT_REPLY = "Pronto, você não vai mais receber mensagens nossas por aqui.".freeze

    def initialize(event:)
      @event = event
    end

    def call
      return unless claim!

      outcome = @event.event_type == "status" ? apply_status : receive_message
      @event.update!(status: outcome == :ignored ? "ignored" : "processed", processed_at: Time.current, error_message: nil)
    rescue StandardError => e
      fail!(e)
    end

    private

    def claim!
      WebhookEvent.where(id: @event.id, status: "pending")
        .update_all(status: "processing", attempts: @event.attempts + 1, updated_at: Time.current) == 1
    ensure
      @event.reload
    end

    def apply_status
      status = @event.payload
      message = Message.find_by(channel_account_id: @event.channel_account_id, provider_message_id: status["id"])
      return :ignored if message.nil?

      error = Array(status["errors"]).first.to_h
      Messaging::ApplyStatus.call(message: message, status: status["status"],
        at: Time.zone.at(status["timestamp"].to_i), error_code: error["code"]&.to_s,
        error_message: error["title"] || error["message"])
    end

    def receive_message
      payload = @event.payload
      account = @event.channel_account
      message = Messaging::RecordInbound.call(account: account, channel: "whatsapp", from_address: payload["from"],
        body: text_of(payload), external_id: payload["id"], received_at: Time.zone.at(payload["timestamp"].to_i))
      return :ignored if message.nil?

      opt_out(message) if opt_out?(message.body)
    end

    def text_of(payload)
      payload.dig("text", "body") || payload.dig("button", "text") ||
        payload.dig("interactive", "button_reply", "title") || payload.dig("interactive", "list_reply", "title") ||
        "[#{payload['type']}]"
    end

    def opt_out?(body) = OPT_OUT_WORDS.include?(I18n.transliterate(body.to_s.strip.downcase).delete(".!"))

    def opt_out(message)
      # O número de quem escreveu e o cadastrado no contato (podem diferir no nono dígito).
      sender = message.from_address.then { |from| from.start_with?("+") ? from : "+#{from}" }
      [ sender, message.contact&.phone_e164 ].compact.uniq.each do |address|
        Privacy::Suppress.call(channel: "whatsapp", address: address, reason: "whatsapp_opt_out", source_message: message)
      end
      Messaging::Enqueue.call(contact: message.contact, lead: message.lead, channel: "whatsapp",
        account: message.channel_account, body: OPT_OUT_REPLY, idempotency_key: "opt_out_ack:#{message.id}",
        compliance_notice: true)
    end

    def fail!(error)
      Rails.error.report(error, handled: true, context: { webhook_event_id: @event.id })
      failed = @event.attempts >= WebhookEvent::MAX_ATTEMPTS
      WebhookEvent.where(id: @event.id).update_all(status: failed ? "failed" : "pending",
        error_message: error.message.to_s.truncate(500), updated_at: Time.current)
    end
  end
end
