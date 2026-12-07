module Messaging
  # Coloca uma mensagem no outbox: grava "queued" (na transação de quem chamou) e, após o commit, o
  # DeliverMessageJob entrega. A mesma idempotency_key devolve a mensagem já existente.
  class Enqueue < ApplicationService
    def initialize(contact:, lead:, channel:, account:, body:, idempotency_key:, subject: nil, template: nil,
                   step_run_id: nil, sent_by: nil, in_reply_to: nil, compliance_notice: false)
      @contact = contact
      @lead = lead
      @channel = channel
      @account = account
      @body = body
      @idempotency_key = idempotency_key
      @subject = subject
      @template = template&.to_h&.symbolize_keys
      @step_run_id = step_run_id
      @sent_by = sent_by
      @in_reply_to = in_reply_to
      @compliance_notice = compliance_notice
    end

    def call
      existing = Message.find_by(idempotency_key: @idempotency_key)
      return existing if existing

      raise NotEligible, "no_channel_account" if @account.nil?

      address = eligible_address!

      transaction(requires_new: true) do
        conversation = find_conversation
        message = conversation.messages.create!(attributes(address))
        conversation.update!(last_message_at: message.created_at, lead: @lead || conversation.lead,
          subject: conversation.subject || @subject)
        message
      end
    rescue ActiveRecord::RecordNotUnique
      Message.find_by!(idempotency_key: @idempotency_key)
    end

    private

    def transaction(**, &) = ActiveRecord::Base.transaction(**, &)

    # Aviso de privacidade (confirmação do descadastro) só precisa de endereço.
    def eligible_address!
      if @compliance_notice
        address = Privacy::Eligibility.address_for(@contact, @channel)
        raise NotEligible, "no_address" if address.nil?

        return address
      end

      verdict = Privacy::Eligibility.check(contact: @contact, channel: @channel)
      raise NotEligible, verdict.reason unless verdict.ok

      verdict.address
    end

    def find_conversation
      Conversation.create_or_find_by!(contact: @contact, channel: @channel, channel_account: @account) do |conversation|
        conversation.lead = @lead
      end
    end

    def attributes(address)
      {
        direction: "outbound", channel: @channel, status: "queued", contact: @contact, lead: @lead,
        channel_account: @account, step_run_id: @step_run_id, sent_by: @sent_by, idempotency_key: @idempotency_key,
        subject: @subject, body: @body, to_address: address, from_address: from_address,
        email_message_id: (email_message_id if @channel == "email"), in_reply_to: @in_reply_to,
        template_name: @template&.dig(:name), template_language: @template&.dig(:language),
        template_params: Array(@template&.dig(:params)), compliance_notice: @compliance_notice
      }
    end

    def from_address
      @channel == "email" ? @account.setting(:from_address) : @account.setting(:display_phone)
    end

    # Gerado já na fila para que novas tentativas usem o mesmo Message-ID (o servidor descarta duplicatas
    # e as respostas casam pela thread).
    def email_message_id
      domain = @account.setting(:from_address).to_s.split("@").last.presence || "salesflow.local"
      "<#{SecureRandom.uuid}@#{domain}>"
    end
  end
end
