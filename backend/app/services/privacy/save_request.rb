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
