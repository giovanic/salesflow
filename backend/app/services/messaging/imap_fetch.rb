module Messaging
  # Lê as mensagens novas de uma caixa IMAP: respostas viram mensagens recebidas (RecordInbound),
  # bounces marcam a mensagem original e descadastram o endereço quando permanentes. O ponteiro
  # (imap_last_uid) só avança depois de cada mensagem tratada; reler é seguro (dedupe pelo Message-ID).
  class ImapFetch < ApplicationService
    BATCH = 100

    def initialize(account:)
      @account = account
    end

    def call
      adapter = @account.adapter
      return @account.update_column(:imap_last_uid, adapter.latest_uid) if @account.imap_last_uid.nil?

      adapter.fetch_since(@account.imap_last_uid, limit: BATCH).each do |uid, raw|
        handle_safely(uid, raw)
        @account.update_column(:imap_last_uid, uid)
      end
    rescue Channels::Errors::AuthFailed => e
      @account.update!(status: "error", status_message: e.message.to_s.truncate(500))
    rescue Channels::Errors::Base => e
      Rails.logger.warn("[imap] conta #{@account.id}: #{e.message}")
    end

    private

    # Um e-mail que não dá para gravar (corpo com byte nulo, cabeçalho quebrado…) é reportado e pulado:
    # senão cada leitura falharia de novo nele e a caixa nunca mais seria lida.
    def handle_safely(uid, raw)
      ActiveRecord::Base.transaction(requires_new: true) { handle(Mail.new(raw)) }
    rescue Channels::Errors::Base
      raise
    rescue StandardError => e
      Rails.error.report(e, handled: true, context: { channel_account_id: @account.id, imap_uid: uid })
    end

    def handle(mail)
      bounce = BounceParser.parse(mail)
      return handle_bounce(bounce) if bounce
      return if own_message?(mail)

      RecordInbound.call(account: @account, channel: "email", from_address: Array(mail.from).first,
        body: ReplyText.from_mail(mail), subject: mail.subject, external_id: bracket(mail.message_id),
        email_message_id: bracket(mail.message_id), in_reply_to: bracket(Array(mail.in_reply_to).first),
        references: Array(mail.references).map { |id| bracket(id) }, received_at: mail.date&.to_time || Time.current)
    end

    def handle_bounce(bounce)
      return unless bounce[:permanent] && bounce[:original_message_id]

      message = Message.outbound.find_by(email_message_id: bounce[:original_message_id])
      return if message.nil? || message.bounced?

      message.update!(status: "bounced", error_code: bounce[:status], error_message: "E-mail devolvido pelo servidor")
      Privacy::Suppress.call(channel: "email", address: message.to_address, reason: "bounced", source_message: message)
    end

    def own_message?(mail)
      Array(mail.from).first.to_s.casecmp?(@account.setting(:from_address).to_s)
    end

    def bracket(id) = id.presence && "<#{id.to_s.delete('<>')}>"
  end
end
