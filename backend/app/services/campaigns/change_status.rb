module Campaigns
  # Ciclo da campanha: rascunho → em andamento ⇄ pausada → encerrada.
  #   - iniciar exige cadência ativa e começa as inscrições que esperavam (`next_run_at` = agora);
  #   - pausar muda só a campanha: o motor só executa campanhas em andamento, e ao retomar o passo vencido
  #     sai uma vez, no próximo horário da janela (nunca em rajada);
  #   - encerrar para todas as inscrições em andamento com `campaign_finished`.
  class ChangeStatus < ApplicationService
    TRANSITIONS = {
      "draft" => %w[running finished], "running" => %w[paused finished], "paused" => %w[running finished], "finished" => []
    }.freeze

    def initialize(campaign:, status:)
      @campaign = campaign
      @status = status.to_s
    end

    def call
      return @campaign if @status == @campaign.status

      unless TRANSITIONS.fetch(@campaign.status, []).include?(@status)
        raise ApplicationError::BusinessRule, "Não é possível mudar a campanha de #{@campaign.status} para #{@status}"
      end

      starting = []
      transaction do
        @campaign.lock!
        case @status
        when "running" then starting = start
        when "finished" then finish
        end
        @campaign.update!(status: @status)
      end
      starting.each { |id| RunEnrollmentJob.perform_later(@campaign.organization_id, id) }
      @campaign
    end

    private

    def start
      if @campaign.draft?
        Plans::Limits.current.check!(:campaigns)
        cadence = @campaign.cadence
        if cadence.status != "active" || cadence.steps.empty?
          raise ApplicationError::BusinessRule, "Ative a cadência (com ao menos um passo) antes de iniciar a campanha"
        end
      end

      @campaign.started_at ||= Time.current
      waiting = @campaign.enrollments.where(status: "active", next_run_at: nil, current_position: 0)
      ids = waiting.pluck(:id)
      waiting.update_all(next_run_at: Time.current, updated_at: Time.current)
      ids
    end

    def finish
      @campaign.finished_at = Time.current
      @campaign.enrollments.running.find_each do |enrollment|
        Cadences::Interrupt.call(enrollment: enrollment, reason: "campaign_finished")
      end
    end
  end
end
