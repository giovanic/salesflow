require "mail"

module Messaging
  # Monta o e-mail de uma mensagem: texto + HTML gerado das quebras de linha, com a assinatura da organização
  # (EmailSignature), sem imagens de rastreamento, com rodapé de descadastro e os cabeçalhos List-Unsubscribe (RFC 2369)
  # e List-Unsubscribe-Post (RFC 8058). O corpo fica simples de propósito: prospecção com cara de propaganda cai em spam.
  module EmailBuilder
    FOOTER = "Não quer mais receber estes e-mails? Descadastre-se: %<url>s".freeze
    LOGO_BOX = [ 160, 44 ].freeze # tamanho máximo do logo no e-mail, em px
    TEMPLATE = "messaging/email".freeze

    def self.build(message)
      account = message.channel_account
      token = Privacy::UnsubscribeToken.for_message(message)
      page_url = "#{Rails.configuration.x.app_url}/descadastro/#{token}"
      one_click_url = "#{Rails.configuration.x.api_url}/api/v1/unsubscribe/#{token}"
      signature = EmailSignature.new(message)

      mail = Mail.new
      mail.from = Mail::Address.new(account.setting(:from_address)).tap { |a| a.display_name = account.setting(:from_name) }.format
      mail.to = message.to_address
      mail.subject = message.subject.to_s
      mail.message_id = message.email_message_id
      thread(mail, message)
      mail["List-Unsubscribe"] = "<#{one_click_url}>"
      mail["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click"
      add_bodies(mail, message.organization, signature, page_url)
      mail
    end

    def self.thread(mail, message)
      return if message.in_reply_to.blank?

      references = message.conversation.messages.where.not(email_message_id: nil).where.not(id: message.id)
        .order(:created_at).limit(20).pluck(:email_message_id)
      mail.in_reply_to = message.in_reply_to
      mail.references = (references | [ message.in_reply_to ]).join(" ")
    end

    # O logo vai dentro do e-mail (cid), e não por link: aparece mesmo em quem bloqueia imagens externas e não serve
    # para rastrear a abertura.
    def self.add_bodies(mail, organization, signature, page_url)
      text = "#{signature.body}\n\n#{signature.to_text}\n\n--\n#{format(FOOTER, url: page_url)}"
      logo = logo_part(organization)
      html = ActionController::Base.renderer.render(template: TEMPLATE, formats: [ :html ], layout: false, assigns: {
        signature: signature, page_url: page_url, logo_url: logo&.url, logo_size: logo && logo_size(organization)
      })

      mail.content_type = "multipart/alternative"
      mail.text_part = Mail::Part.new { content_type "text/plain; charset=UTF-8"; body text }
      html_part = Mail::Part.new { content_type "text/html; charset=UTF-8"; body html }
      return mail.html_part = html_part if logo.nil?

      related = Mail::Part.new { content_type "multipart/related" }
      related.add_part(html_part)
      related.add_part(logo)
      mail.add_part(related)
    end

    def self.logo_part(organization)
      return unless organization.logo.attached?

      data = organization.logo.download
      part = Mail::Part.new(content_type: "image/png", content_disposition: %(inline; filename="logo.png"),
        content_transfer_encoding: "base64", body: [ data ].pack("m"))
      part.add_content_id("<logo-#{organization.logo.blob.id}@salesflow>")
      part
    rescue ActiveStorage::FileNotFoundError => e
      # Falta do arquivo não pode segurar a mensagem: sai com a inicial da organização.
      Rails.error.report(e, handled: true)
      nil
    end

    # O Outlook ignora max-width: o tamanho vai em `width` e `height`.
    def self.logo_size(organization)
      width, height = organization.logo.blob.metadata.values_at("logo_width", "logo_height")
      scale = [ LOGO_BOX[0] / width.to_f, LOGO_BOX[1] / height.to_f, 1 ].min
      [ (width * scale).round, (height * scale).round ].map { |side| [ side, 1 ].max }
    end
  end
end
