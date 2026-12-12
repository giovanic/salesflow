module Privacy
  # Anonimiza o titular (LGPD art. 18, VI e art. 12): apaga o que identifica a pessoa nos contatos e em tudo que é
  # deles, e mantém os registros (etapa, datas, responsáveis, situação) para os relatórios não mudarem. Os endereços
  # seguem bloqueados pelo resumo em `suppressions`. Tudo por SQL direto: callback gravaria os valores antigos no
  # histórico. Contato já anonimizado é ignorado; devolve a contagem por tabela.
  class AnonymizeSubject < ApplicationService
    TABLES = %i[contacts leads activities meetings conversations messages history_events audit_logs ai_requests
                suppressions].freeze
    # O que os indicadores e a linha do tempo leem dos eventos: ids, situações e origem, nunca texto livre.
    KEPT_METADATA = %w[owner_id via to_kind campaign_id meeting_id import_id].freeze
    KEPT_REASONS = CadenceEnrollment::STOP_REASONS
    REMOVED_JSON = %("#{REMOVED}").freeze

    # `block`: cria bloqueio novo para os endereços (pedido do titular). Na retenção automática, só os bloqueios que já
    # existiam continuam: a pessoa não pediu para não ser contatada.
    def initialize(contacts:, request: nil, block: true)
      @contact_ids = Array(contacts).map(&:id)
      @request = request
      @block = block
    end

    def call
      @counts = TABLES.index_with(0)
      transaction do
        @contacts = Contact.where(id: @contact_ids, anonymized_at: nil).order(:id).lock.to_a
        next if @contacts.empty?

        load_related
        # Antes de limpar os endereços, que são a chave do bloqueio.
        block_addresses
        stop_cadences
        clear_messages
        clear_activities_and_meetings
        clear_ai_requests
        clear_audit_logs
        clear_history
        clear_leads
        clear_contacts
        audit
      end
      purge_reports if @contacts.any?
      @counts
    end

    private

    def load_related
      @ids = @contacts.map(&:id)
      @leads = Lead.where(contact_id: @ids)
      @lead_ids = @leads.ids
      @conversations = Conversation.where(contact_id: @ids)
      @conversation_ids = @conversations.ids
      @messages = Message.where(contact_id: @ids).or(Message.where(conversation_id: @conversation_ids))
      @meetings = Meeting.where(lead_id: @lead_ids)
      @addresses = addresses
    end

    # { "email" => [...], "whatsapp" => [...], "phone" => [...] }, do cadastro e das mensagens trocadas.
    def addresses
      emails = @contacts.map(&:email)
      phones = @contacts.map(&:phone)
      @messages.distinct.pluck(:channel, :direction, :to_address, :from_address).each do |channel, direction, to, from|
        address = direction == "inbound" ? from : to
        channel == "email" ? emails << bare_email(address) : phones << international(address)
      end
      phones = normalize("phone", phones)
      { "email" => normalize("email", emails), "whatsapp" => phones, "phone" => phones }
    end

    def normalize(channel, raw) = raw.filter_map { |value| Suppression.normalize_address(channel, value) }.uniq

    def bare_email(address) = address.to_s[/<([^<>]+)>/, 1] || address

    def international(address) = address.blank? || address.start_with?("+") ? address : "+#{address}"

    def block_addresses
      suppression_ids = @addresses.flat_map { |channel, list| list.filter_map { |address| suppression_id(channel, address) } }
      suppression_ids |= Suppression.where(source_message_id: @messages.select(:id)).where.not(address: nil).ids
      @suppression_ids = suppression_ids
      @counts[:suppressions] = Suppression.where(id: suppression_ids)
        .update_all(address: nil, notes: nil, updated_at: Time.current)
    end

    # Linha existente (pelo endereço ou pelo resumo) ou uma nova com o motivo `erasure`.
    def suppression_id(channel, address)
      digest = AddressDigest.call(ActsAsTenant.current_tenant.id, channel, address)
      scope = Suppression.where(channel: channel)
      existing = scope.where(address: address).or(scope.where(address_digest: digest)).first
      if existing.nil?
        return unless @block

        return Suppression.create!(channel: channel, address: address, reason: "erasure").id
      end

      existing.update_columns(address_digest: digest) if existing.address_digest.nil?
      existing.id
    end

    def stop_cadences = Cadences::Interrupt.for_contacts(@contacts, reason: "privacy")

    def clear_messages
      @counts[:messages] = @messages.update_all([ <<~SQL.squish, { removed: REMOVED, now: Time.current } ])
        subject = CASE WHEN subject IS NULL THEN NULL ELSE :removed END,
        body = CASE WHEN body IS NULL THEN NULL ELSE :removed END,
        template_params = '[]', to_address = NULL, from_address = NULL, error_message = NULL,
        provider_message_id = CASE WHEN channel = 'whatsapp' AND provider_message_id IS NOT NULL
          THEN 'anon:' || encode(digest(provider_message_id, 'sha256'), 'hex') ELSE provider_message_id END,
        status = CASE WHEN status = 'queued' THEN 'canceled' ELSE status END, next_attempt_at = NULL,
        updated_at = :now
      SQL
      @counts[:conversations] = @conversations.update_all([ <<~SQL.squish, { removed: REMOVED, now: Time.current } ])
        subject = CASE WHEN subject IS NULL THEN NULL ELSE :removed END, status = 'closed', unread_count = 0,
        updated_at = :now
      SQL
    end

    # O resultado de ligação vem de uma lista fechada ("Atendeu", "Não atendeu"…): não identifica ninguém e fica.
    def clear_activities_and_meetings
      activities = Activity.where(contact_id: @ids).or(Activity.where(lead_id: @lead_ids))
      @counts[:activities] = activities.update_all([ <<~SQL.squish, { removed: REMOVED, now: Time.current, calls: Crm::LogCall::OUTCOMES.values } ])
        subject = CASE WHEN subject IS NULL THEN NULL ELSE :removed END,
        body = CASE WHEN body IS NULL THEN NULL ELSE :removed END,
        outcome = CASE WHEN outcome IS NULL OR outcome IN (:calls) THEN outcome ELSE :removed END, updated_at = :now
      SQL
      @counts[:meetings] = @meetings.update_all([ <<~SQL.squish, { removed: REMOVED, now: Time.current } ])
        location = CASE WHEN location IS NULL THEN NULL ELSE :removed END,
        notes = CASE WHEN notes IS NULL THEN NULL ELSE :removed END,
        outcome = CASE WHEN outcome IS NULL THEN NULL ELSE :removed END,
        canceled_reason = CASE WHEN canceled_reason IS NULL THEN NULL ELSE :removed END, updated_at = :now
      SQL
    end

    # Sem o `input_digest` o pedido também não é reaproveitado.
    def clear_ai_requests
      requests = AiRequest.where(lead_id: @lead_ids).or(AiRequest.where(conversation_id: @conversation_ids))
        .or(AiRequest.where(meeting_id: @meetings.select(:id)))
      @counts[:ai_requests] = requests.update_all(result: nil, params: {}, feedback_comment: nil, input_digest: nil,
        updated_at: Time.current)
    end

    # Única escrita em `audit_logs` fora da criação: os valores saem, as chaves e o evento ficam.
    def clear_audit_logs
      logs = AuditLog.where(organization_id: ActsAsTenant.current_tenant.id)
      subject_logs = logs.where(auditable_type: "Contact", auditable_id: @ids)
        .or(logs.where(auditable_type: "Lead", auditable_id: @lead_ids))
        .or(logs.where(auditable_type: "Suppression", auditable_id: @suppression_ids))
        .or(logs.where(auditable_type: "Suppression").where("metadata->>'address' IN (?)", @addresses.values.flatten.presence || [ nil ]))
      @counts[:audit_logs] = subject_logs.update_all([ <<~SQL.squish, { removed: REMOVED, keys: %w[address reason] } ])
        changeset = COALESCE((SELECT jsonb_object_agg(key, to_jsonb(CAST(:removed AS text))) FROM jsonb_each(changeset)), '{}'),
        metadata = COALESCE((SELECT jsonb_object_agg(key,
          CASE WHEN key IN (:keys) THEN to_jsonb(CAST(:removed AS text)) ELSE value END) FROM jsonb_each(metadata)), '{}')
      SQL
    end

    # O motivo de descarte alimenta "Motivos de descarte" dos relatórios: fica quando outro lead da organização usa o
    # mesmo texto (então não fala desta pessoa); senão vira o marcador, e o total continua igual.
    def clear_history
      events = HistoryEvent.where(subject_type: "Contact", subject_id: @ids)
        .or(HistoryEvent.where(subject_type: "Lead", subject_id: @lead_ids))
      @counts[:history_events] = events.update_all([ <<~SQL.squish, { removed: REMOVED, kept: KEPT_METADATA, reasons: KEPT_REASONS, shared: shared_lost_reasons } ])
        changeset = CASE WHEN changeset->>'lost_reason' IS NULL THEN '{}'::jsonb
          WHEN changeset->>'lost_reason' IN (:shared) THEN jsonb_build_object('lost_reason', changeset->'lost_reason')
          ELSE jsonb_build_object('lost_reason', CAST(:removed AS text)) END,
        metadata = COALESCE((SELECT jsonb_object_agg(key, value) FROM jsonb_each(metadata)
          WHERE key IN (:kept) OR (key = 'reason' AND value #>> '{}' IN (:reasons))), '{}')
      SQL
    end

    def shared_lost_reasons
      @shared_lost_reasons ||= begin
        mine = HistoryEvent.where(subject_type: "Lead", subject_id: @lead_ids).where("changeset ? 'lost_reason'")
          .distinct.pluck(Arel.sql("changeset->>'lost_reason'")) | @leads.where.not(lost_reason: nil).pluck(:lost_reason)
        shared = Lead.where(lost_reason: mine).where.not(id: @lead_ids).distinct.pluck(:lost_reason)
        shared.presence || [ nil ]
      end
    end

    def clear_leads
      @counts[:leads] = @leads.update_all([ <<~SQL.squish, { removed: REMOVED, shared: shared_lost_reasons, now: Time.current } ])
        notes = NULL, updated_at = :now,
        lost_reason = CASE WHEN lost_reason IS NULL OR lost_reason IN (:shared) THEN lost_reason ELSE :removed END
      SQL
    end

    def clear_contacts
      ContactConsent.where(contact_id: @ids).delete_all
      Tagging.where(taggable_type: "Contact", taggable_id: @ids).delete_all
      @counts[:contacts] = Contact.where(id: @ids).update_all([ <<~SQL.squish, { now: Time.current } ])
        name = 'Titular removido #' || LEFT(CAST(id AS text), 6), email = NULL, phone = NULL, phone_e164 = NULL,
        job_title = NULL, linkedin_url = NULL, notes = NULL, source = NULL, anonymized_at = :now, updated_at = :now
      SQL
    end

    # Relatório de acesso ainda disponível teria tudo o que acabou de ser apagado.
    def purge_reports
      PrivacyRequest.where("contact_ids && ARRAY[?]::uuid[]", @ids).where.not(report_expires_at: nil).find_each(&:purge_report!)
    end

    def audit
      return if @request.nil?

      SaveRequest.audit(@request, "subject_anonymized", counts: @counts.stringify_keys)
    end
  end
end
