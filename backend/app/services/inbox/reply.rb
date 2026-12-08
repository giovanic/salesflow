module Inbox
  # Resposta manual numa conversa (spec §7), pela mesma conta. E-mail sai como resposta (In-Reply-To da
  # última mensagem com Message-ID, assunto com "Re:") e com o rodapé de descadastro; WhatsApp em texto livre
  # só até 24 h depois da última mensagem do contato, depois só com modelo aprovado. A elegibilidade é a
  # mesma do envio automático (descadastrado não recebe nem resposta manual).
  class Reply < ApplicationService
    OUTSIDE_WINDOW = "Mais de 24 h desde a última mensagem do contato: responda com um modelo aprovado".freeze

    def initialize(conversation:, body: nil, subject: nil, template_name: nil, template_params: nil,
                   template_language: nil)
      @conversation = conversation
      @body = body.to_s.strip.presence
      @subject = subject.to_s.strip.presence
      @template_name = template_name.to_s.strip.presence
      @template_params = Array(template_params).map(&:to_s)
      @template_language = template_language.presence || "pt_BR"
    end

    def call
      account = @conversation.channel_account
      raise Messaging::NotEligible, "no_channel_account" unless account&.active?

      template = whatsapp_template(account)
      if whatsapp? && template.nil? && !@conversation.whatsapp_window_open?
        raise ApplicationError::BusinessRule.new(OUTSIDE_WINDOW, code: "outside_window")
      end
      raise ApplicationError::BusinessRule, "Escreva a mensagem" if template.nil? && @body.nil?

      message = Messaging::Enqueue.call(contact: @conversation.contact, lead: @conversation.lead,
        channel: @conversation.channel, account: account, body: template ? template_text(account) : @body,
        subject: (reply_subject unless whatsapp?), template: template, in_reply_to: (thread_id unless whatsapp?),
        sent_by: Current.user, idempotency_key: "reply:#{SecureRandom.uuid}")
      @conversation.update!(status: "open", unread_count: 0)
      message
    end

    private

    def whatsapp? = @conversation.channel == "whatsapp"

    def whatsapp_template(account)
      return unless whatsapp? && @template_name

      known = Array(account.setting(:templates)).map { |template| template["name"] }
      if known.any? && known.exclude?(@template_name)
        raise ApplicationError::BusinessRule, "Modelo não encontrado na conta; sincronize os modelos"
      end

      { name: @template_name, language: @template_language, params: @template_params }
    end

    # Texto do modelo com os parâmetros, para a thread mostrar o que o contato recebeu.
    def template_text(account)
      template = Array(account.setting(:templates)).find { |candidate| candidate["name"] == @template_name }
      return @template_name if template.nil?

      template["body"].to_s.gsub(/\{\{(\d+)\}\}/) { @template_params[Regexp.last_match(1).to_i - 1].to_s }
    end

    def last_with_message_id
      @last_with_message_id ||= @conversation.messages.where.not(email_message_id: nil).order(:created_at, :id).last
    end

    def thread_id = last_with_message_id&.email_message_id

    def reply_subject
      return @subject if @subject

      Cadences::Preview.reply_subject(last_with_message_id&.subject.presence || @conversation.subject.presence || "Contato")
    end
  end
end
