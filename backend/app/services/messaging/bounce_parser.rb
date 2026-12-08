module Messaging
  # Lê um relatório de entrega (DSN, RFC 3464: multipart/report; report-type=delivery-status).
  # Devolve { permanent:, status:, original_message_id: } ou nil se não for bounce.
  module BounceParser
    def self.parse(mail)
      return unless mail.mime_type == "multipart/report"

      report = mail.parts.find { |part| part.mime_type == "message/delivery-status" }
      return if report.nil?

      status = report.body.decoded[/^Status:\s*([245]\.\d{1,3}\.\d{1,3})/i, 1]
      return if status.nil?

      { permanent: status.start_with?("5"), status: status, original_message_id: original_message_id(mail) }
    end

    def self.original_message_id(mail)
      original = mail.parts.find { |part| part.mime_type.in?(%w[message/rfc822 text/rfc822-headers]) }
      id = original && original.body.decoded[/^Message-ID:\s*(<[^>]+>)/i, 1]
      id || mail.body.decoded[/^Original-Message-ID:\s*(<[^>]+>)/i, 1]
    end
  end
end
