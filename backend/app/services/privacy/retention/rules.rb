module Privacy
  module Retention
    # Regras de retenção de uma organização (docs/RETENTION.md). Cada regra é um escopo do que venceu e o que fazer
    # com ele: `preview` só conta, `run` executa, então os dois sempre concordam. Roda dentro do tenant.
    class Rules
      NAMES = %i[webhook_payloads import_files invitations access_reports audit_logs closed_records ai_results
                 message_bodies inactive_contacts].freeze
      TECHNICAL = 30.days
      INVITATIONS = 90.days
      LEGAL = 5.years
      BATCH = 200
      # Contrato e obrigação legal exigem guardar o cadastro: só sai a pedido e com análise do encarregado.
      KEPT_LEGAL_BASES = %w[contract legal_obligation].freeze

      # Prazos que a organização não muda, para a tela.
      FIXED = [
        { key: "webhook_payloads", label: "Conteúdo bruto recebido do WhatsApp", period: "30 dias" },
        { key: "import_files", label: "Planilhas importadas e erros por linha", period: "30 dias após terminar" },
        { key: "exports", label: "Arquivos de exportação", period: "24 horas" },
        { key: "access_reports", label: "Relatórios de acesso de titulares", period: "7 dias" },
        { key: "sessions", label: "Sessões de acesso vencidas", period: "30 dias após vencer" },
        { key: "invitations", label: "E-mail de convites aceitos, revogados ou vencidos", period: "90 dias" },
        { key: "audit_logs", label: "Registros de auditoria", period: "5 anos" },
        { key: "closed_records", label: "Solicitações e incidentes concluídos", period: "5 anos após concluir" }
      ].freeze

      def initialize(organization, now: Time.current)
        @organization = organization
        @now = now
        @settings = Settings.new(organization)
      end

      def preview = NAMES.index_with { |name| scopes(name).sum(&:count) }

      def run = NAMES.index_with { |name| public_send(name) }

      def webhook_payloads = scopes(:webhook_payloads).sum { |scope| scope.update_all(payload: {}) }

      def import_files
        scopes(:import_files).sum do |scope|
          scope.find_each.sum do |import|
            import.file.purge
            import.update_columns(row_errors: [])
            1
          end
        end
      end

      def invitations = scopes(:invitations).sum { |scope| scope.update_all(email: nil) }

      def access_reports = scopes(:access_reports).sum { |scope| scope.find_each.sum { |request| request.purge_report! && 1 } }

      def audit_logs = scopes(:audit_logs).sum(&:delete_all)

      # `destroy` para levar junto os arquivos da solicitação.
      def closed_records = scopes(:closed_records).sum { |scope| scope.find_each.sum { |record| record.destroy! && 1 } }

      # Consumo, custo e avaliação (👍/👎) ficam para os relatórios de uso.
      def ai_results
        scopes(:ai_results).sum { |scope| scope.update_all(result: nil, params: {}, feedback_comment: nil, input_digest: nil) }
      end

      def message_bodies
        scopes(:message_bodies).sum do |scope|
          scope.update_all([ "body = :removed, subject = CASE WHEN subject IS NULL THEN NULL ELSE :removed END, template_params = '[]'",
            { removed: REMOVED } ])
        end
      end

      def inactive_contacts
        scopes(:inactive_contacts).sum do |scope|
          scope.in_batches(of: BATCH).sum { |batch| AnonymizeSubject.call(contacts: batch.to_a, block: false)[:contacts] }
        end
      end

      private

      # Um ou mais escopos com o que venceu na regra; regra desligada não tem escopo.
      # (Sem Array.wrap: ele carregaria os registros do escopo.)
      def scopes(name)
        scope = send(:"#{name}_scope")
        scope.is_a?(Array) ? scope : [ scope ].compact
      end

      def webhook_payloads_scope = WebhookEvent.where(received_at: ...(@now - TECHNICAL)).where("payload <> '{}'::jsonb")

      # Planilha enviada e nunca executada também vence, a partir da última mudança.
      def import_files_scope
        with_file = ActiveStorage::Attachment.where(record_type: "DataImport", name: "file").select(:record_id)
        expired = DataImport.where("COALESCE(data_imports.finished_at, data_imports.updated_at) < ?", @now - TECHNICAL)
          .where.not(status: %w[queued processing])
        expired.where(id: with_file).or(expired.where("row_errors <> '[]'::jsonb"))
      end

      def invitations_scope
        Invitation.where.not(email: nil)
          .where("COALESCE(accepted_at, revoked_at, expires_at) < ?", @now - INVITATIONS)
      end

      def access_reports_scope = PrivacyRequest.where(report_expires_at: ..@now)

      def audit_logs_scope = AuditLog.where(organization_id: @organization.id, created_at: ...(@now - LEGAL))

      def closed_records_scope
        [ PrivacyRequest.where(completed_at: ...(@now - LEGAL)), PrivacyIncident.where(closed_at: ...(@now - LEGAL)) ]
      end

      def ai_results_scope
        AiRequest.where(created_at: ...(@now - @settings.ai_results_days.days)).where.not(status: AiRequest::OPEN_STATUSES)
          .where("result IS NOT NULL OR feedback_comment IS NOT NULL OR params <> '{}'::jsonb OR input_digest IS NOT NULL")
      end

      # Só conversa encerrada e sem mensagem nova no prazo.
      def message_bodies_scope
        return if @settings.message_bodies_months.nil?

        idle = Conversation.where(status: "closed")
          .where("COALESCE(last_message_at, updated_at) < ?", @now - @settings.message_bodies_months.months)
        Message.where(conversation_id: idle.select(:id)).where.not(body: [ nil, REMOVED ])
      end

      # Sem lead em andamento e sem nada acontecendo no prazo. Cadastro alterado há pouco conta como movimento.
      def inactive_contacts_scope
        return if @settings.inactive_contacts_months.nil?

        limit = @now - @settings.inactive_contacts_months.months
        Contact.identified.where(contacts: { updated_at: ...limit }).where.not(legal_basis: KEPT_LEGAL_BASES)
          .where.not(id: busy_leads(limit)).where.not(id: recent(Activity, :occurred_at, limit))
          .where.not(id: recent(Activity, :created_at, limit)).where.not(id: recent(Message, :created_at, limit))
          .where.not(id: Meeting.joins(:lead).where(scheduled_at: limit..).where.not(leads: { contact_id: nil }).select("leads.contact_id"))
          .where("NOT EXISTS (SELECT 1 FROM privacy_requests WHERE privacy_requests.organization_id = contacts.organization_id " \
                 "AND privacy_requests.status IN ('open', 'in_progress') AND contacts.id = ANY (privacy_requests.contact_ids))")
      end

      def busy_leads(limit)
        Lead.joins(:pipeline_stage).where.not(contact_id: nil)
          .where("pipeline_stages.kind = 'open' OR leads.stage_changed_at >= ?", limit).select(:contact_id)
      end

      def recent(model, column, limit) = model.where(column => limit..).where.not(contact_id: nil).select(:contact_id)
    end
  end
end
