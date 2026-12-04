module Meetings
  # Registra o desfecho de uma reunião agendada: realizada, não compareceu ou cancelada.
  # Realizada atualiza a "última atividade" do lead. O evento vai para o histórico do lead.
  class ChangeStatus < ApplicationService
    FINAL = %w[held no_show canceled].freeze

    def initialize(meeting:, status:, outcome: nil, canceled_reason: nil)
      @meeting = meeting
      @status = status.to_s
      @outcome = outcome
      @canceled_reason = canceled_reason
    end

    def call
      unless FINAL.include?(@status)
        raise ApplicationError.new("Situação inválida", code: "validation_failed",
          details: { status: [ "deve ser held, no_show ou canceled" ] })
      end
      raise ApplicationError::BusinessRule, "Esta reunião já foi concluída ou cancelada" unless @meeting.scheduled?

      transaction do
        @meeting.update!(status: @status, outcome: @outcome, canceled_reason: @status == "canceled" ? @canceled_reason : nil)
        touch_lead if @meeting.held?
        changeset = { "outcome" => @meeting.outcome, "canceled_reason" => @meeting.canceled_reason }.compact
        @meeting.lead.record_history!("meeting_#{@status}", changeset, metadata: { "meeting_id" => @meeting.id })
      end
      @meeting
    end

    private

    def touch_lead
      lead = @meeting.lead
      return if lead.last_activity_at && lead.last_activity_at >= @meeting.scheduled_at

      lead.update_column(:last_activity_at, @meeting.scheduled_at)
    end
  end
end
