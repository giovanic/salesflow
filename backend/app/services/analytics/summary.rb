module Analytics
  # Totais do período para o público: indicadores do catálogo, leads por etapa (agora), conversões e
  # descartes do período com os motivos mais comuns, e reuniões por situação.
  class Summary < ApplicationService
    LOST_REASONS = 5

    def initialize(period:, audience:)
      @period = period
      @audience = audience
    end

    def call
      {
        period: { from: @period.from.iso8601, to: @period.to.iso8601 },
        totals: totals, funnel: funnel, converted: stage_events("won").count, lost: stage_events("lost").count,
        lost_reasons: lost_reasons, meetings: meetings
      }
    end

    private

    def totals
      counts = Counter.call(period: @period, user_ids: @audience.user_ids, keep_unowned: @audience.all?).values
      METRIC_KEYS.index_with { |metric| counts.sum { _1[metric].to_i } }
    end

    def funnel
      stats = @audience.scope(Lead.all, :owner_id).group(:pipeline_stage_id)
        .pluck(:pipeline_stage_id, Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(estimated_value), 0)"))
        .to_h { |id, count, value| [ id, [ count, value.to_f ] ] }
      PipelineStage.ordered.map do |stage|
        count, value = stats.fetch(stage.id, [ 0, 0.0 ])
        { stage: { id: stage.id, name: stage.name, kind: stage.kind, color: stage.color }, count: count, value: value }
      end
    end

    def stage_events(kind)
      events = HistoryEvent.where(subject_type: "Lead", action: "stage_changed", created_at: @period.range)
        .where("history_events.metadata->>'to_kind' = ?", kind)
      @audience.scope_history_owner(events)
    end

    def lost_reasons
      reason = Arel.sql("history_events.changeset->>'lost_reason'")
      stage_events("lost").where("history_events.changeset->>'lost_reason' IS NOT NULL").group(reason).order(Arel.sql("COUNT(*) DESC"), reason)
        .limit(LOST_REASONS).count.map { |text, count| { reason: text, count: count } }
    end

    def meetings
      counts = @audience.scope(Meeting.where(scheduled_at: @period.range), :booked_by_id).group(:status).count
      result = Meeting::STATUSES.index_with { counts.fetch(_1, 0) }
      concluded = result["held"] + result["no_show"]
      result.merge("attendance_rate" => concluded.zero? ? nil : (result["held"].to_f / concluded).round(2))
    end
  end
end
