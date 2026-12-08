require "net/smtp"
require "net/imap"

module Channels
  # Caixa de e-mail comum: envia por SMTP e lê respostas e bounces por IMAP (senha de app no Gmail/Outlook).
  class SmtpImap
    TIMEOUT = 10

    def initialize(account)
      @account = account
    end

    def test_connection
      with_smtp { |_session| nil }
      with_imap { |imap| imap.select("INBOX") }
      true
    end

    def deliver(message)
      mail = Messaging::EmailBuilder.build(message)
      with_smtp { |session| session.send_message(mail.encoded, setting(:from_address), message.to_address) }
      Result.new(provider_message_id: message.email_message_id, email_message_id: message.email_message_id)
    end

    # Mensagens da caixa de entrada com UID maior que `uid`: [[uid, texto bruto]]. BODY.PEEK não marca
    # como lida na caixa do SDR.
    def fetch_since(uid, limit: 100)
      with_imap do |imap|
        imap.select("INBOX")
        # "N:*" sempre devolve ao menos a última mensagem, mesmo com UID menor: filtrar.
        uids = imap.uid_search([ "UID", "#{uid + 1}:*" ]).select { |found| found > uid }.sort.first(limit)
        next [] if uids.empty?

        imap.uid_fetch(uids, "BODY.PEEK[]").to_a.map { |data| [ data.attr["UID"], data.attr["BODY[]"] ] }
          .sort_by(&:first)
      end
    end

    def latest_uid
      with_imap do |imap|
        imap.select("INBOX")
        imap.uid_search([ "ALL" ]).max || 0
      end
    end

    private

    def with_smtp(&)
      smtp = Net::SMTP.new(setting(:smtp_host), setting(:smtp_port).to_i)
      smtp.open_timeout = TIMEOUT
      smtp.read_timeout = TIMEOUT
      setting(:smtp_port).to_i == 465 ? smtp.enable_tls : smtp.enable_starttls_auto
      smtp.start(helo_domain, setting(:smtp_username), credential(:smtp_password), :login, &)
    rescue Net::SMTPAuthenticationError => e
      raise Errors::AuthFailed, "SMTP recusou o login: #{e.message.strip}"
    rescue Net::SMTPFatalError, Net::SMTPSyntaxError => e
      raise Errors::Permanent.new("SMTP recusou: #{e.message.strip}", code: e.message[0, 3])
    rescue Net::SMTPServerBusy, *HttpClient::NETWORK_ERRORS => e
      raise Errors::Transient, "SMTP indisponível: #{e.message}"
    end

    def with_imap
      imap = Net::IMAP.new(setting(:imap_host), port: (setting(:imap_port) || 993).to_i, ssl: true, open_timeout: TIMEOUT)
      imap.login(setting(:imap_username), credential(:imap_password))
      yield imap
    rescue Net::IMAP::NoResponseError => e
      raise Errors::AuthFailed, "IMAP recusou o login: #{e.message}"
    rescue Net::IMAP::Error, *HttpClient::NETWORK_ERRORS => e
      raise Errors::Transient, "IMAP indisponível: #{e.message}"
    ensure
      close_imap(imap)
    end

    def close_imap(imap)
      imap&.logout
      imap&.disconnect
    rescue StandardError
      nil
    end

    def helo_domain = setting(:from_address).to_s.split("@").last.presence || "localhost"
    def setting(key) = @account.setting(key)
    def credential(key) = @account.credentials[key.to_s]
  end
end
