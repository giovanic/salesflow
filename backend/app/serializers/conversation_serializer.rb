# Contextos: `policy_context` (o pundit_user) inclui `can_reply`; `previews` ({ conversation_id => texto })
# o trecho da última mensagem; `messages` a thread (abrir a conversa).
class ConversationSerializer < ApplicationSerializer
  PREVIEW_LENGTH = 140

  def as_json
    json = {
      id: record.id, channel: record.channel, status: record.status, subject: record.subject,
      unread_count: record.unread_count, last_message_at: time(record.last_message_at),
      last_inbound_at: time(record.last_inbound_at),
      whatsapp_window_open: record.channel == "whatsapp" ? record.whatsapp_window_open? : nil,
      contact: { id: record.contact.id, name: record.contact.name },
      lead: record.lead && { id: record.lead.id, name: record.lead.display_name, owner_id: record.lead.owner_id },
      channel_account: record.channel_account && { id: record.channel_account.id, name: record.channel_account.name,
                                                   sandbox: record.channel_account.sandbox? }
    }
    json[:preview] = context[:previews][record.id]&.squish&.truncate(PREVIEW_LENGTH) if context.key?(:previews)
    json[:can_reply] = ConversationPolicy.new(context[:policy_context], record).reply? if context[:policy_context]
    json[:messages] = MessageSerializer.many(context[:messages]) if context[:messages]
    json
  end
end
