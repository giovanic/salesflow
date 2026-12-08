module Messaging
  # Texto de uma resposta por e-mail sem a citação da mensagem anterior.
  module ReplyText
    QUOTE_HEADERS = [
      /^Em .+(escreveu|wrote):\s*$/i,
      /^On .+wrote:\s*$/i,
      /^-{2,}\s*(Original Message|Mensagem original)\s*-{2,}/i,
      /^De: .+$/i
    ].freeze

    def self.from_mail(mail)
      part = mail.multipart? ? (mail.text_part || mail.html_part) : mail
      text = part&.decoded.to_s
      text = ActionController::Base.helpers.strip_tags(text) if part&.mime_type == "text/html"
      strip_quote(text.encode("UTF-8", invalid: :replace, undef: :replace))
    end

    def self.strip_quote(text)
      lines = []
      text.to_s.gsub("\r\n", "\n").each_line do |line|
        break if QUOTE_HEADERS.any? { |pattern| line.match?(pattern) }
        next if line.start_with?(">")

        lines << line
      end
      lines.join.strip
    end
  end
end
