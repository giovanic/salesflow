require "mail"

module Messaging
  # Grava uma mensagem recebida (e-mail lido por IMAP, WhatsApp pelo webhook, simulação do sandbox).
  # Casa a conversa pela thread (In-Reply-To/References) ou pelo remetente; sem casar, devolve nil.
  # Idempotente pelo id externo na conta. Abre a conversa, atualiza a última atividade do lead e
  # interrompe as cadências do contato (motivo "replied").
  class RecordInbound < ApplicationService
    def initialize(account:, channel:, from_address:, body:, external_id:, received_at:, subject: nil,
                   email_message_id: nil, in_reply_to: nil, references: [])
      @account = account
      @channel = channel
      @from_address = from_address.to_s
      @body = body
      @external_id = external_id
      @received_at = received_at || Time.current
      @subject = subject
      @email_message_id = email_message_id
      @in_reply_to = in_reply_to
      @references = Array(references)
    end

    def call
      existing = Message.find_by(channel_account_id: @account.id, provider_message_id: @external_id)
      return existing if existing

      conversation = thread_conversation
      # Titular anonimizado não volta a ter mensagem gravada pela thread antiga.
      conversation = nil if conversation&.contact&.anonymized?
      contact = conversation&.contact || contact_by_sender
      return if contact.nil?

      message = ActiveRecord::Base.transaction(requires_new: true) { record(conversation, contact) }
      interrupt(contact)
      message
    rescue ActiveRecord::RecordNotUnique
      Message.find_by!(channel_account_id: @account.id, provider_message_id: @external_id)
    end

    private

    def record(conversation, contact)
      lead = Lead.with_status("open").where(contact_id: contact.id).order(created_at: :desc).first || conversation&.lead
      conversation ||= Conversation.create_or_find_by!(contact: contact, channel: @channel, channel_account: @account)
      message = conversation.messages.create!(
        direction: "inbound", channel: @channel, status: "received", contact: contact, lead: lead,
        channel_account: @account, provider_message_id: @external_id, email_message_id: @email_message_id,
        in_reply_to: @in_reply_to, subject: @subject&.truncate(250), body: @body.to_s.truncate(50_000),
        from_address: @from_address, received_at: @received_at
      )
      conversation.update!(status: "open", lead: lead || conversation.lead, last_message_at: @received_at,
        last_inbound_at: @received_at, unread_count: conversation.unread_count + 1)
      touch_lead(lead)
      message
    end

    def thread_conversation
      ids = [ @in_reply_to, *@references ].compact_blank
      return if ids.empty?

      Message.where(email_message_id: ids, channel_account_id: @account.id).order(created_at: :desc).first&.conversation
    end

    def contact_by_sender
      if @channel == "email"
        address = Mail::Address.new(@from_address).address.to_s.downcase rescue @from_address.downcase
        Contact.find_by(email: address)
      else
        phone = Privacy::Phone.e164(@from_address.start_with?("+") ? @from_address : "+#{@from_address}")
        phone && Contact.where(phone_e164: Privacy::Phone.variants(phone)).order(:created_at).first
      end
    end

    def touch_lead(lead)
      return if lead.nil? || (lead.last_activity_at && lead.last_activity_at >= @received_at)

      lead.update_column(:last_activity_at, @received_at)
    end

    # Qualquer mensagem do contato interrompe a cadência dele.
    def interrupt(contact)
      Cadences::Interrupt.for_contacts([ contact ], reason: "replied")
    end
  end
end
