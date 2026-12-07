module Analytics
  # Números por pessoa num período: os indicadores do catálogo (METRICS) e os de carteira.
  # Uma consulta agrupada por indicador, dentro do tenant. `user_ids` é uma lista ou :all.
  # Devolve { user_id => { indicador => n } }, só com valores diferentes de zero.
  class Counter < ApplicationService
    PORTFOLIO = %w[open_leads leads_received stale_leads].freeze
    KEYS = (METRIC_KEYS + PORTFOLIO).freeze
    STALE_AFTER = 7.days

    # `keep_unowned`: guarda sob a chave nil o que não tem pessoa (eventos anteriores à Sprint 3, lead
    # sem dono, reunião sem quem agendou), para o total da organização bater com as contagens diretas.
    def initialize(period:, user_ids:, keep_unowned: false)
      @range = period.range
      @user_ids = user_ids
      @keep_unowned = keep_unowned
    end

    def call
      result = Hash.new { |hash, key| hash[key] = {} }
      counts.each do |metric, by_user|
        by_user.each do |user_id, value|
          next if (user_id.nil? && !@keep_unowned) || value.zero?

          result[user_id][metric] = (result[user_id][metric] || 0) + value
        end
      end
      result.default_proc = nil
      result
    end

    private

    def counts
      [
        [ "activities", done_activities ],
        [ "activities", completed_tasks ],
        [ "calls", for_users(Activity.where(kind: "call", occurred_at: @range), :user_id) ],
        [ "meetings_booked", for_users(Meeting.where(created_at: @range), :booked_by_id) ],
        [ "meetings_held", for_users(Meeting.where(status: "held", scheduled_at: @range), :booked_by_id) ],
        [ "leads_converted", by_history_owner(stage_events("won")) ],
        [ "meetings_received", for_users(Meeting.where.not(status: "canceled").where(scheduled_at: @range), :assigned_to_id) ],
        [ "meetings_attended", for_users(Meeting.where(status: "held", scheduled_at: @range), :assigned_to_id) ],
        [ "open_leads", for_users(Lead.with_status("open"), :owner_id) ],
        [ "leads_received", by_history_owner(lead_events.where(action: %w[created owner_changed])) ],
        [ "stale_leads", for_users(stale_leads, :owner_id) ]
      ]
    end

    def done_activities = for_users(Activity.where.not(kind: "task").where(occurred_at: @range), :user_id)
    def completed_tasks = for_users(Activity.where(kind: "task", completed_at: @range), :user_id)

    def stale_leads
      Lead.with_status("open").where("COALESCE(leads.last_activity_at, leads.created_at) < ?", STALE_AFTER.ago)
    end

    def lead_events = HistoryEvent.where(subject_type: "Lead", created_at: @range)

    def stage_events(kind) = lead_events.where(action: "stage_changed").where("history_events.metadata->>'to_kind' = ?", kind)

    def for_users(scope, column)
      scope = scope.where(column => @user_ids) unless @user_ids == :all
      scope.group(column).count
    end

    def by_history_owner(scope)
      owner = Arel.sql("history_events.metadata->>'owner_id'")
      scope = scope.where("history_events.metadata->>'owner_id' IN (?)", @user_ids.presence || [ nil ]) unless @user_ids == :all
      scope.group(owner).count
    end
  end
end
