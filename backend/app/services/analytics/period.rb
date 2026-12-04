module Analytics
  # Período de datas inclusivas (`from`..`to`) no fuso da organização. `range` é o intervalo de
  # horários correspondente, aberto no fim (meia-noite do dia seguinte a `to`).
  class Period
    MAX_DAYS = 366

    attr_reader :from, :to, :time_zone

    def self.parse(params, time_zone:)
      params = params.to_h.with_indifferent_access
      today = Time.current.in_time_zone(time_zone).to_date
      from = params[:from].present? ? date!(params[:from], :from) : today.beginning_of_month
      to = params[:to].present? ? date!(params[:to], :to) : (params[:from].present? ? from : today.end_of_month)
      invalid!(:to, "deve ser igual ou posterior ao início") if to < from
      invalid!(:to, "o período pode ter no máximo #{MAX_DAYS} dias") if (to - from).to_i + 1 > MAX_DAYS
      new(from: from, to: to, time_zone: time_zone)
    end

    def self.for_goal(goal, time_zone:)
      to = goal.period == "week" ? goal.starts_on + 6 : goal.starts_on.end_of_month
      new(from: goal.starts_on, to: to, time_zone: time_zone)
    end

    def self.date!(value, field)
      Date.iso8601(value.to_s)
    rescue Date::Error
      invalid!(field, "não é uma data válida (AAAA-MM-DD)")
    end

    def self.invalid!(field, message)
      raise ApplicationError.new("Período inválido: #{message}", code: "validation_failed", details: { field => [ message ] })
    end
    private_class_method :date!, :invalid!

    def initialize(from:, to:, time_zone:)
      @from = from
      @to = to
      @time_zone = time_zone
    end

    def range
      zone = ActiveSupport::TimeZone[time_zone]
      zone.local(from.year, from.month, from.day)...zone.local(to.year, to.month, to.day) + 1.day
    end

    def week? = from.monday? && to == from + 6
    def month? = from.day == 1 && to == from.end_of_month

    def goal_period
      return "week" if week?

      "month" if month?
    end
  end
end
