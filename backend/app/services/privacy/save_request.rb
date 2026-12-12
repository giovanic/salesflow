module Privacy
  # Registro e andamento de uma solicitação de titular. A auditoria leva só o tipo: nome, e-mail e telefone do
  # titular ficam na própria solicitação, que tem prazo de retenção.
  class SaveRequest
    CREATE_ATTRIBUTES = %i[kind subject_name subject_email subject_phone received_at received_via notes].freeze
    UPDATE_ATTRIBUTES = %i[notes response].freeze

    def self.create(attributes)
      request = PrivacyRequest.new(attributes.to_h.symbolize_keys.slice(*CREATE_ATTRIBUTES))
      request.created_by = Current.user
      request.transaction do
        request.save!
        audit(request, "created")
      end
      request
    end

    def self.update(request, attributes)
      change(request) { request.update!(attributes.to_h.symbolize_keys.slice(*UPDATE_ATTRIBUTES)) }
    end

    def self.verify_identity(request)
      change(request) do
        next if request.identity_verified?

        request.update!(identity_verified_at: Time.current, identity_verified_by: Current.user, status: "in_progress")
        audit(request, "identity_verified")
      end
    end

    def self.complete(request, response:)
      change(request) do
        require_identity!(request)
        request.update!(status: "completed", completed_at: Time.current, completed_by: Current.user,
          response: response.presence || request.response)
        audit(request, "completed")
      end
    end

    def self.reject(request, reason:)
      change(request) do
        request.update!(status: "rejected", completed_at: Time.current, completed_by: Current.user,
          rejection_reason: reason)
        audit(request, "rejected")
      end
    end

    # Contatos que o encarregado reconheceu como o titular.
    def self.select_contacts(request, ids)
      ids = Array(ids).map(&:to_s).uniq
      change(request) do
        found = Contact.identified.where(id: ids).ids
        if found.size != ids.size
          raise ApplicationError::BusinessRule.new("Contato não encontrado ou já anonimizado", code: "invalid_contacts")
        end

        request.update!(contact_ids: ids, status: "in_progress")
      end
    end

    def self.anonymize(request, confirmation:)
      counts = nil
      change(request) do
        require_kind!(request, "deletion")
        contacts = selected_contacts!(request)
        unless confirmation.to_s.squish.casecmp?(contacts.first.name)
          raise ApplicationError::BusinessRule.new("Digite o nome do contato para confirmar", code: "confirmation_mismatch")
        end

        counts = AnonymizeSubject.call(contacts: contacts, request: request)
      end
      counts
    end

    # Enfileira o relatório de acesso (AccessReportJob).
    def self.request_report(request)
      change(request) do
        require_kind!(request, "access", "information")
        selected_contacts!(request)
      end
      AccessReportJob.perform_later(request.organization_id, request.id, Current.user&.id)
      request
    end

    # Oposição: bloqueia e-mail, WhatsApp e ligação dos contatos marcados e dos endereços informados no pedido.
    # Devolve quantos endereços ficaram bloqueados.
    def self.suppress(request)
      count = 0
      change(request) do
        require_kind!(request, "opposition")
        require_identity!(request)
        contacts = Contact.where(id: request.contact_ids).to_a
        emails = contacts.map(&:email) << request.subject_email
        phones = contacts.map(&:phone) << request.subject_phone
        { "email" => emails, "whatsapp" => phones, "phone" => phones }.each do |channel, raw|
          raw.filter_map { |address| Suppression.normalize_address(channel, address) }.uniq.each do |address|
            Suppress.call(channel: channel, address: address, reason: "manual", audit: true)
            count += 1
          end
        end
        raise ApplicationError::BusinessRule, "Nenhum endereço válido para bloquear" if count.zero?

        request.update!(status: "in_progress")
        audit(request, "subject_suppressed", count: count)
      end
      count
    end

    # Contatos marcados, na ordem da seleção (o primeiro é o da confirmação).
    def self.selected_contacts!(request)
      require_identity!(request)
      found = Contact.where(id: request.contact_ids).index_by(&:id)
      contacts = request.contact_ids.filter_map { |id| found[id] }
      return contacts if contacts.any?

      raise ApplicationError::BusinessRule.new("Marque os contatos do titular antes", code: "contacts_required")
    end

    def self.require_kind!(request, *kinds)
      return if kinds.include?(request.kind)

      raise ApplicationError::BusinessRule.new("Ação não se aplica a este tipo de solicitação", code: "invalid_kind")
    end

    # Trava a linha (dois cliques não repetem a ação) e recusa solicitação encerrada.
    def self.change(request)
      request.with_lock do
        unless request.pending?
          raise ApplicationError::BusinessRule.new("Esta solicitação já foi encerrada", code: "request_closed")
        end

        yield
      end
      request
    end

    def self.require_identity!(request)
      return if request.identity_verified?

      raise ApplicationError::BusinessRule.new("Confira a identidade do titular antes", code: "identity_required")
    end

    def self.audit(request, event, **metadata)
      AuditLog.record!("privacy_request.#{event}", auditable: request,
        metadata: { "kind" => request.kind }.merge(metadata.stringify_keys))
    end
  end
end
