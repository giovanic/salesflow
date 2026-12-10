module Ai
  module Context
    # O que a IA sabe de um lead, montado com a visibilidade de quem pediu. Nunca leva e-mail, telefone,
    # LinkedIn, CPF/CNPJ ou o telefone da empresa; textos livres passam por Scrub. Mais recente primeiro.
    class LeadSnapshot
      ACTIVITIES = 30
      MESSAGES = 30
      MEETINGS = 10
      STAGE_CHANGES = 10
      ACTIVITY_BODY = 500
      MESSAGE_BODY = 1000
      NOTES = 1000

      def self.call(context, lead, include_messages: true) = new(context, lead, include_messages).call

      def initialize(context, lead, include_messages)
        @context = context
        @lead = lead
        @include_messages = include_messages
      end

      def call
        {
          "lead" => lead_data, "contato" => contact_data, "empresa" => company_data, "atividades" => activities,
          "mensagens" => @include_messages ? messages : [], "reunioes" => meetings, "etapas" => stages,
          "historico_etapas" => stage_changes, "cadencia" => cadence
        }
      end

      private

      def lead_data
        stage = @lead.pipeline_stage
        {
          "etapa" => stage.name, "tipo_etapa" => stage.kind,
          "dias_na_etapa" => ((Time.current - @lead.stage_changed_at) / 1.day).floor,
          "valor_estimado" => @lead.estimated_value&.to_f, "origem" => @lead.source, "tags" => @lead.tags.map(&:name),
          "notas" => Scrub.text(@lead.notes, NOTES), "motivo_descarte" => @lead.lost_reason,
          "criado_em" => @lead.created_at.to_date.iso8601, "responsavel" => @lead.owner&.name
        }
      end

      def contact_data
        contact = @lead.contact
        contact && { "nome" => contact.name, "cargo" => contact.job_title, "notas" => Scrub.text(contact.notes, NOTES),
                     "base_legal" => contact.legal_basis }
      end

      def company_data
        company = @lead.company
        company && { "nome" => company.name, "dominio" => company.domain, "segmento" => company.segment,
                     "porte" => company.size, "cidade" => company.city, "uf" => company.state,
                     "descricao" => Scrub.text(company.description, NOTES) }
      end

      def activities
        @lead.activities.includes(:user).order(occurred_at: :desc).limit(ACTIVITIES).map do |activity|
          { "tipo" => activity.kind, "data" => activity.occurred_at.iso8601, "assunto" => Scrub.text(activity.subject, 200),
            "corpo" => Scrub.text(activity.body, ACTIVITY_BODY), "resultado" => activity.outcome,
            "prazo" => activity.due_at&.iso8601, "concluida" => activity.completed_at.present?, "por" => activity.user&.name }
        end
      end

      def messages
        return [] unless @lead.contact_id

        conversations = ConversationPolicy::Scope.new(@context, Conversation.where(contact_id: @lead.contact_id)).resolve
        Message.where(conversation_id: conversations.select(:id)).order(created_at: :desc).limit(MESSAGES).map do |message|
          { "direcao" => message.direction == "inbound" ? "recebida" : "enviada", "canal" => message.channel,
            "data" => (message.received_at || message.sent_at || message.created_at).iso8601,
            "assunto" => Scrub.text(message.subject, 200), "corpo" => Scrub.text(message.body, MESSAGE_BODY),
            "situacao" => message.status }
        end
      end

      def meetings
        @lead.meetings.order(scheduled_at: :desc).limit(MEETINGS).map do |meeting|
          { "quando" => meeting.scheduled_at.iso8601, "situacao" => meeting.status, "duracao_min" => meeting.duration_minutes,
            "notas" => Scrub.text(meeting.notes, ACTIVITY_BODY), "resultado" => meeting.outcome }
        end
      end

      def stages = PipelineStage.ordered.map { |stage| { "nome" => stage.name, "tipo" => stage.kind } }

      def stage_changes
        HistoryEvent.where(subject_type: "Lead", subject_id: @lead.id, action: "stage_changed")
          .order(created_at: :desc).limit(STAGE_CHANGES).map do |event|
            from, to = event.changeset["stage"]
            { "de" => from, "para" => to, "data" => event.created_at.iso8601 }
          end
      end

      def cadence
        enrollment = @lead.cadence_enrollments.includes(:campaign).order(created_at: :desc).first
        enrollment && { "campanha" => enrollment.campaign&.name, "situacao" => enrollment.status,
                        "motivo_parada" => enrollment.stop_reason, "passo_atual" => enrollment.current_position }
      end
    end
  end
end
