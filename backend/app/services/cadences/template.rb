module Cadences
  # Variáveis dos textos da cadência: {{contato.primeiro_nome}} ou, com valor padrão,
  # {{contato.primeiro_nome|tudo bem}}. Sem dado e sem padrão, fica vazio.
  module Template
    VARIABLES = %w[contato.nome contato.primeiro_nome contato.cargo empresa.nome remetente.nome remetente.assinatura].freeze
    PATTERN = /\{\{\s*([\w.]+)\s*(?:\|([^}]*))?\}\}/

    def self.render(text, contact:, sender:)
      values = values_for(contact, sender)
      text.to_s.gsub(PATTERN) do
        name = Regexp.last_match(1)
        fallback = Regexp.last_match(2).to_s.strip
        values.fetch(name, nil).presence || fallback
      end
    end

    def self.unknown_variables(text) = text.to_s.scan(PATTERN).map(&:first).uniq - VARIABLES

    def self.values_for(contact, sender)
      {
        "contato.nome" => contact&.name,
        "contato.primeiro_nome" => contact&.name.to_s.split.first,
        "contato.cargo" => contact&.job_title,
        "empresa.nome" => contact&.company&.name,
        "remetente.nome" => sender&.name,
        "remetente.assinatura" => signature(sender)
      }
    end

    def self.signature(sender)
      return if sender.nil?

      ChannelAccount.sender_for(channel: "email", user: sender)&.then do |account|
        account.user_id == sender.id ? account.setting(:signature) : nil
      end.presence || sender.name
    end
  end
end
