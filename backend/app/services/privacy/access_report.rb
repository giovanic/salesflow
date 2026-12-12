module Privacy
  # Relatório de acesso do titular (LGPD art. 18, I, II, V e VII): tudo o que a organização guarda sobre os contatos
  # marcados na solicitação e com quem compartilha. Em JSON (portabilidade) e HTML (leitura e impressão), com o mesmo
  # conteúdo. Só entram registros dos contatos marcados: nada de outras pessoas da mesma empresa.
  class AccessReport < ApplicationService
    CHANNELS = { "email" => "E-mail", "whatsapp" => "WhatsApp", "phone" => "Ligação" }.freeze
    CONSENTS = { "opted_in" => "Aceitou receber", "opted_out" => "Pediu para não receber" }.freeze
    ACTIVITIES = { "note" => "Nota", "call" => "Ligação", "email" => "E-mail", "meeting" => "Reunião",
                   "whatsapp" => "WhatsApp", "task" => "Tarefa" }.freeze
    MEETINGS = { "scheduled" => "Agendada", "held" => "Realizada", "no_show" => "Não compareceu",
                 "canceled" => "Cancelada" }.freeze
    SUPPRESSIONS = { "unsubscribed" => "Descadastro", "bounced" => "E-mail devolvido", "complained" => "Marcado como spam",
                     "manual" => "Incluído pela organização", "whatsapp_opt_out" => "Pediu para sair pelo WhatsApp",
                     "erasure" => "Exclusão a pedido do titular" }.freeze

    def initialize(request)
      @request = request
      @organization = request.organization
      @zone = ActiveSupport::TimeZone[@organization.timezone] || Time.zone
    end

    def call
      data = build
      html = ActionController::Base.render(template: "privacy/access_report", layout: false, locals: { report: data })
      { json: JSON.pretty_generate(data), html: html }
    end

    private

    def build
      @contacts = Contact.where(id: @request.contact_ids).includes(:company, :tags, :consents).order(:name, :id).to_a
      @ids = @contacts.map(&:id)
      @leads = Lead.where(contact_id: @ids).includes(:pipeline_stage, :company).order(:created_at).to_a
      @lead_ids = @leads.map(&:id)
      {
        "organizacao" => @organization.name, "gerado_em" => time(Time.current),
        "titular" => { "nome" => @request.subject_name, "email" => @request.subject_email,
                       "telefone" => @request.subject_phone }.compact,
        "contatos" => @contacts.map { |contact| contact_data(contact) },
        "leads" => @leads.map { |lead| lead_data(lead) },
        "atividades" => activities, "reunioes" => meetings, "conversas" => conversations,
        "supressoes" => suppressions, "compartilhamento" => sharing
      }
    end

    def contact_data(contact)
      {
        "nome" => contact.name, "email" => contact.email, "telefone" => contact.phone, "cargo" => contact.job_title,
        "empresa" => contact.company&.name, "linkedin" => contact.linkedin_url, "anotacoes" => contact.notes,
        "origem" => contact.source, "base_legal" => Exports::Columns::LEGAL_BASES[contact.legal_basis],
        "tags" => contact.tags.map(&:name).join(", ").presence, "cadastrado_em" => time(contact.created_at),
        "consentimentos" => contact.consents.map do |consent|
          { "canal" => CHANNELS[consent.channel], "situacao" => CONSENTS[consent.status], "origem" => consent.source,
            "registrado_em" => time(consent.recorded_at) }
        end
      }.compact
    end

    def lead_data(lead)
      { "etapa" => lead.pipeline_stage.name, "origem" => lead.source, "motivo_do_descarte" => lead.lost_reason,
        "anotacoes" => lead.notes, "criado_em" => time(lead.created_at), "ultima_atividade_em" => time(lead.last_activity_at) }.compact
    end

    def activities
      Activity.where(contact_id: @ids).or(Activity.where(lead_id: @lead_ids)).order(:occurred_at).map do |activity|
        { "data" => time(activity.occurred_at), "tipo" => ACTIVITIES[activity.kind], "assunto" => activity.subject,
          "resultado" => activity.outcome, "texto" => activity.body }.compact
      end
    end

    def meetings
      Meeting.where(lead_id: @lead_ids).order(:scheduled_at).map do |meeting|
        { "data" => time(meeting.scheduled_at), "situacao" => MEETINGS[meeting.status], "local" => meeting.location,
          "resultado" => meeting.outcome, "anotacoes" => meeting.notes, "motivo_do_cancelamento" => meeting.canceled_reason }.compact
      end
    end

    def conversations
      Conversation.where(contact_id: @ids).includes(:messages).order(:created_at).map do |conversation|
        { "canal" => CHANNELS[conversation.channel], "assunto" => conversation.subject,
          "mensagens" => conversation.messages.sort_by(&:created_at).map { |message| message_data(message) } }.compact
      end
    end

    def message_data(message)
      { "data" => time(message.sent_at || message.received_at || message.created_at),
        "direcao" => message.inbound? ? "Recebida do titular" : "Enviada ao titular",
        "assunto" => message.subject, "texto" => message.body }.compact
    end

    def suppressions
      addresses = @contacts.flat_map { |contact| [ [ "email", contact.email ], [ "whatsapp", contact.phone ], [ "phone", contact.phone ] ] }
      addresses += [ [ "email", @request.subject_email ], [ "whatsapp", @request.subject_phone ], [ "phone", @request.subject_phone ] ]
      digests = addresses.filter_map { |channel, address| AddressDigest.call(@organization.id, channel, address) }.uniq
      Suppression.where(address_digest: digests).order(:created_at).map do |suppression|
        { "canal" => CHANNELS[suppression.channel], "motivo" => SUPPRESSIONS[suppression.reason], "desde" => time(suppression.created_at) }
      end
    end

    # Operadores que recebem dado do titular, pelo que está ligado na organização (art. 18, VII).
    def sharing
      providers = ChannelAccount.distinct.pluck(:provider)
      list = [ { "com" => "SalesFlow", "finalidade" => "Sistema de gestão comercial usado pela organização" } ]
      if providers.include?("smtp_imap")
        list << { "com" => "Provedor de e-mail da organização", "finalidade" => "Envio e recebimento de e-mails" }
      end
      if providers.include?("whatsapp_cloud")
        list << { "com" => "Meta (WhatsApp)", "finalidade" => "Envio e recebimento de mensagens de WhatsApp" }
      end
      if Ai::Settings.new(@organization).enabled?
        list << { "com" => "Anthropic (EUA) — IA", "finalidade" => "Resumos e sugestões, sem e-mail, telefone nem documentos" }
      end
      list
    end

    def time(value) = value&.in_time_zone(@zone)&.strftime("%d/%m/%Y %H:%M")
  end
end
