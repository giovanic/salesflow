require "mail"

module Messaging
  # Monta o e-mail de uma mensagem: texto + HTML gerado das quebras de linha, sem imagens de rastreamento,
  # com rodapé de descadastro e os cabeçalhos List-Unsubscribe (RFC 2369) e List-Unsubscribe-Post (RFC 8058).
  module EmailBuilder
    FOOTER = "Não quer mais receber estes e-mails? Descadastre-se: %<url>s".freeze

    def self.build(message)
      account = message.channel_account
      token = Privacy::UnsubscribeToken.generate_for_contact(message.contact, "email")
      page_url = "#{Rails.configuration.x.app_url}/descadastro/#{token}"
      one_click_url = "#{Rails.configuration.x.api_url}/api/v1/unsubscribe/#{token}"
      text = "#{message.body}\n\n--\n#{format(FOOTER, url: page_url)}"
      html = html_body(message.body, page_url)

      mail = Mail.new
      mail.from = Mail::Address.new(account.setting(:from_address)).tap { |a| a.display_name = account.setting(:from_name) }.format
      mail.to = message.to_address
      mail.subject = message.subject.to_s
      mail.message_id = message.email_message_id
      thread(mail, message)
      mail["List-Unsubscribe"] = "<#{one_click_url}>"
      mail["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click"
      mail.text_part = Mail::Part.new { content_type "text/plain; charset=UTF-8"; body text }
      mail.html_part = Mail::Part.new { content_type "text/html; charset=UTF-8"; body html }
      mail
    end

    def self.thread(mail, message)
      return if message.in_reply_to.blank?

      references = message.conversation.messages.where.not(email_message_id: nil).where.not(id: message.id)
        .order(:created_at).limit(20).pluck(:email_message_id)
      mail.in_reply_to = message.in_reply_to
      mail.references = (references | [ message.in_reply_to ]).join(" ")
    end

    def self.html_body(body, page_url)
      escaped = ERB::Util.html_escape(body.to_s).gsub(/\r?\n/, "<br>")
      link = %(<a href="#{ERB::Util.html_escape(page_url)}">Descadastre-se</a>)
      <<~HTML
        <!doctype html><html><body style="font-family: Arial, sans-serif; font-size: 14px; line-height: 1.5">
        <div>#{escaped}</div>
        <p style="margin-top: 24px; color: #6b7280; font-size: 12px">Não quer mais receber estes e-mails? #{link}</p>
        </body></html>
      HTML
    end
  end
end
