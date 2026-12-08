module Campaigns
  # Resultados da campanha, ao vivo (spec §6):
  #   - inscritos, por situação e interrompidos por motivo;
  #   - mensagens dos passos por canal: enviadas (saíram para o provedor), entregues (entregue ou lida),
  #     falhas e bounces;
  #   - contatados: inscrições com ao menos uma mensagem enviada; responderam: contatadas cujo contato mandou
  #     mensagem depois do primeiro envio (e até 14 dias após o fim da cadência);
  #     taxa de resposta = responderam / contatados (nula sem contatados);
  #   - reuniões criadas e leads convertidos depois da inscrição; descadastros depois da inscrição.
  class Stats < ApplicationService
    CONTACTED = <<~SQL.squish.freeze
      EXISTS (SELECT 1 FROM cadence_step_runs runs JOIN messages ON messages.id = runs.message_id
              WHERE runs.enrollment_id = cadence_enrollments.id AND messages.sent_at IS NOT NULL)
    SQL
    # Resposta = mensagem do contato depois da primeira mensagem enviada pela inscrição e, se a cadência já
    # terminou, até REPLY_GRACE depois do fim. Quem não foi contatado não "respondeu" (taxa ≤ 100%).
    REPLY_GRACE_DAYS = 14
    REPLIED = <<~SQL.squish.freeze
      EXISTS (SELECT 1 FROM messages inbound
              WHERE inbound.contact_id = cadence_enrollments.contact_id AND inbound.direction = 'inbound'
              AND inbound.received_at >= (SELECT MIN(sent.sent_at) FROM cadence_step_runs runs
                                          JOIN messages sent ON sent.id = runs.message_id
                                          WHERE runs.enrollment_id = cadence_enrollments.id)
              AND (COALESCE(cadence_enrollments.stopped_at, cadence_enrollments.completed_at) IS NULL
                   OR inbound.received_at <= COALESCE(cadence_enrollments.stopped_at, cadence_enrollments.completed_at)
                                             + INTERVAL '#{REPLY_GRACE_DAYS} days'))
    SQL
    OPTED_OUT = <<~SQL.squish.freeze
      EXISTS (SELECT 1 FROM contact_consents consents WHERE consents.contact_id = cadence_enrollments.contact_id
              AND consents.status = 'opted_out' AND consents.recorded_at >= cadence_enrollments.created_at)
    SQL

    # Resumo da lista de campanhas: { campaign_id => { enrolled, active, contacted, replied, reply_rate } }.
    def self.summaries(campaign_ids)
      base = CadenceEnrollment.where(campaign_id: campaign_ids)
      enrolled = base.group(:campaign_id).count
      active = base.where(status: "active").group(:campaign_id).count
      contacted = base.where(CONTACTED).group(:campaign_id).count
      replied = base.where(REPLIED).group(:campaign_id).count
      campaign_ids.index_with do |id|
        { enrolled: enrolled.fetch(id, 0), active: active.fetch(id, 0), contacted: contacted.fetch(id, 0),
          replied: replied.fetch(id, 0), reply_rate: rate(replied.fetch(id, 0), contacted.fetch(id, 0)) }
      end
    end

    def self.rate(part, total) = total.zero? ? nil : (part * 100.0 / total).round(1)

    def initialize(campaign)
      @campaign = campaign
    end

    def call
      contacted = enrollments.where(CONTACTED).count
      replied = enrollments.where(REPLIED).count
      {
        enrolled: enrollments.count, by_status: enrollments.group(:status).count,
        stop_reasons: enrollments.where.not(stop_reason: nil).group(:stop_reason).count,
        messages: ChannelAccount::CHANNELS.index_with { |channel| message_counts(channel) }.symbolize_keys,
        contacted: contacted, replied: replied, reply_rate: self.class.rate(replied, contacted),
        meetings_booked: meetings_booked, converted: converted, opted_out: enrollments.where(OPTED_OUT).count
      }
    end

    private

    def enrollments = @campaign.enrollments

    def message_counts(channel)
      messages = Message.outbound.where(channel: channel,
        step_run_id: CadenceStepRun.where(enrollment_id: enrollments.select(:id)).select(:id))
      {
        sent: messages.where.not(sent_at: nil).count, delivered: messages.where(status: %w[delivered read]).count,
        failed: messages.where(status: "failed").count, bounced: messages.where(status: "bounced").count
      }
    end

    def meetings_booked
      Meeting.joins("JOIN cadence_enrollments ON cadence_enrollments.lead_id = meetings.lead_id")
        .where(cadence_enrollments: { campaign_id: @campaign.id })
        .where("meetings.created_at >= cadence_enrollments.created_at").distinct.count(:id)
    end

    def converted
      enrollments.joins(lead: :pipeline_stage).where(pipeline_stages: { kind: "won" })
        .where("leads.stage_changed_at >= cadence_enrollments.created_at").count
    end
  end
end
