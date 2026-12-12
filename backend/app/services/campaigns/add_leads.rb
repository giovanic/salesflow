module Campaigns
  # Inscreve leads numa campanha (até 500 por vez). Com `dry_run`, só conta quem entra e agrupa quem fica de
  # fora por motivo, sem gravar. `scope` são os leads que quem pede enxerga (LeadPolicy::Scope): um id fora
  # dele cancela o lote todo (404).
  #
  # Motivos: no_contact, lead_closed (ganho/perdido), already_enrolled (cadência em andamento ou já nesta
  # campanha), not_eligible (o contato não pode receber pelo canal do primeiro passo).
  # Em campanha em andamento a inscrição começa na hora; em rascunho, quando a campanha for iniciada.
  class AddLeads < ApplicationService
    LIMIT = 500

    def initialize(campaign:, lead_ids:, scope:, dry_run:)
      @campaign = campaign
      @lead_ids = Array(lead_ids).map(&:to_s).uniq
      @scope = scope
      @dry_run = dry_run
    end

    def call
      raise ApplicationError::BusinessRule, "Campanha encerrada não recebe leads" if @campaign.finished?
      raise ApplicationError::BusinessRule, "Até #{LIMIT} leads por vez" if @lead_ids.size > LIMIT

      leads = load_leads
      skipped = Hash.new { |hash, key| hash[key] = [] }
      accepted = leads.reject do |lead|
        reason = skip_reason(lead)
        skipped[reason] << lead.id if reason
        reason
      end

      added = @dry_run ? accepted.size : enroll(accepted, skipped)
      { added: added, skipped: skipped.to_h }
    end

    private

    def load_leads
      found = @scope.where(id: @lead_ids).includes(:pipeline_stage, contact: :consents).index_by(&:id)
      raise ActiveRecord::RecordNotFound, "Lead não encontrado" if found.size != @lead_ids.size

      @lead_ids.map { |id| found.fetch(id) }
    end

    def skip_reason(lead)
      return "no_contact" if lead.contact.nil? || lead.contact.anonymized?
      return "lead_closed" unless lead.status == "open"
      return "already_enrolled" if busy_lead_ids.include?(lead.id)
      return "not_eligible" unless eligible?(lead.contact)

      nil
    end

    def busy_lead_ids
      @busy_lead_ids ||= CadenceEnrollment.running.where(lead_id: @lead_ids)
        .or(CadenceEnrollment.where(campaign_id: @campaign.id, lead_id: @lead_ids)).pluck(:lead_id).to_set
    end

    def eligible?(contact)
      step = first_step
      return true if step.nil? || step.kind == "task"

      Privacy::Eligibility.check(contact: contact, channel: step.kind == "call" ? "phone" : step.kind).ok
    end

    def first_step = @campaign.cadence.steps.first

    def enroll(leads, skipped)
      running = @campaign.running?
      created = []
      transaction do
        leads.each do |lead|
          enrollment = create_enrollment(lead, running)
          next skipped["already_enrolled"] << lead.id if enrollment.nil?

          lead.record_history!("cadence_enrolled", metadata: { "campaign_id" => @campaign.id })
          created << enrollment
        end
      end
      created.each { |enrollment| RunEnrollmentJob.perform_later(enrollment.organization_id, enrollment.id) } if running
      created.size
    end

    # Savepoint: outra inscrição em andamento gravada agora para o mesmo lead desfaz só esta.
    def create_enrollment(lead, running)
      CadenceEnrollment.transaction(requires_new: true) do
        @campaign.enrollments.create!(cadence: @campaign.cadence, lead: lead, contact: lead.contact, status: "active",
          enrolled_by: Current.user, next_run_at: (Time.current if running))
      end
    rescue ActiveRecord::RecordNotUnique
      nil
    end
  end
end
