module Api
  module V1
    # Caixa de entrada: ?scope=mine (conversas dos leads de que sou dono), ?contact_id=, ?channel=, ?status=open|closed,
    # ?unread=1.
    class ConversationsController < ApplicationController
      INCLUDES = [ :contact, :channel_account, { lead: %i[contact company] } ].freeze
      MESSAGES_LIMIT = 500

      before_action :require_organization!

      def index
        authorize Conversation
        records, meta = paginate(filtered(policy_scope(Conversation).includes(*INCLUDES)))
        records = records.to_a
        render_data(ConversationSerializer.many(records, policy_context: pundit_user, previews: previews(records)),
          meta: meta)
      end

      # Abrir a conversa zera as não lidas.
      def show
        conversation = find_conversation
        authorize conversation
        conversation.update_columns(unread_count: 0) if conversation.unread_count.positive?
        messages = conversation.messages.includes(:sent_by).order(created_at: :desc, id: :desc).limit(MESSAGES_LIMIT)
        render_data(ConversationSerializer.one(conversation, policy_context: pundit_user, messages: messages.to_a.reverse))
      end

      def reply
        conversation = find_conversation
        authorize conversation, :reply?
        message = Inbox::Reply.call(conversation: conversation, **reply_params.to_h.symbolize_keys)
        render_data(MessageSerializer.one(message), status: :created)
      end

      def status
        conversation = find_conversation
        authorize conversation, :status?
        status = params.require(:status)
        raise ApplicationError::BusinessRule, "Situação inválida" unless Conversation::STATUSES.include?(status)

        conversation.update!(status: status)
        render_data(serialize(conversation))
      end

      # Só em conta sandbox (senão 404): simula resposta, entrega ou falha.
      def simulate
        conversation = find_conversation
        authorize conversation, :simulate?
        Inbox::Simulate.call(conversation: conversation, event: params.require(:event), body: params[:body])
        render_data(serialize(conversation.reload))
      end

      private

      def find_conversation = policy_scope(Conversation).includes(*INCLUDES).find(params[:id])

      def filtered(scope)
        scope = scope.where(lead_id: Lead.where(owner_id: Current.user.id).select(:id)) if params[:scope] == "mine"
        scope = scope.where(contact_id: params[:contact_id]) if params[:contact_id].present?
        scope = scope.where(channel: params[:channel]) if params[:channel].present?
        scope = scope.where(status: params[:status]) if params[:status].present?
        scope = scope.where("conversations.unread_count > 0") if params[:unread] == "1"
        scope.order(Arel.sql("conversations.last_message_at DESC NULLS LAST, conversations.id DESC"))
      end

      def previews(records)
        Message.where(conversation_id: records.map(&:id))
          .select("DISTINCT ON (messages.conversation_id) messages.conversation_id, messages.body, messages.template_name")
          .order(:conversation_id, created_at: :desc, id: :desc)
          .to_h { |message| [ message.conversation_id, message.body.presence || message.template_name ] }
      end

      def reply_params
        params.permit(:body, :subject, :template_name, :template_language, template_params: [])
      end

      def serialize(conversation) = ConversationSerializer.one(conversation, policy_context: pundit_user)
    end
  end
end
