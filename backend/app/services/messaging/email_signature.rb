module Messaging
  # Assinatura visual dos e-mails enviados aos contatos: nome de quem assina, as linhas da caixa (cargo, telefone, site) e
  # a organização. É a marca do cliente, nunca a do SalesFlow. Se o texto já termina com o nome ou com a assinatura
  # ({{remetente.assinatura}}), esse final sai do corpo para não aparecer duas vezes.
  class EmailSignature
    attr_reader :body, :name, :company

    def initialize(message)
      account = message.channel_account
      from_name = account.setting(:from_name).presence
      saved = normalize(account.setting(:signature))
      names = [ message.sent_by&.name, message.lead&.owner&.name, from_name ].compact_blank
      @company = message.organization.name
      @body, signer = split(normalize(message.body), names, saved)
      @name = signer || from_name || @company
      @lines = saved.lines.map { |line| without_name(line.strip) }.reject { |line| line.blank? || line == @company }
    end

    # Sem repetir a organização quando é ela quem assina.
    def details = [ *@lines, (company unless company == name) ].compact

    def to_text = [ name, *details ].join("\n")

    private

    def normalize(text) = text.to_s.gsub(/\r\n?/, "\n").rstrip

    # "Ana Lima | Diretora" vira "Diretora"; "Analista", de uma Ana, fica como está.
    def without_name(line) = line.sub(/\A#{Regexp.escape(name)}(?![[:word:]])[\s,|·—–-]*/, "")

    # [corpo sem a assinatura, nome de quem assinou]
    def split(text, names, saved)
      ending = [ saved, *names ].compact_blank.find { |candidate| text.end_with?("\n#{candidate}") }
      return [ text, nil ] if ending.nil?

      [ text.delete_suffix(ending).rstrip, (ending if names.include?(ending)) ]
    end
  end
end
