module Cadences
  # Janela de envio da cadência no fuso da organização: dias da semana (0 = domingo) e minutos
  # [início, fim). `next_open_at(time)` devolve o próprio horário se estiver dentro, senão a próxima abertura.
  class SendWindow
    def initialize(cadence, timezone)
      @days = Array(cadence.send_days)
      @start = cadence.send_start_minute
      @finish = cadence.send_end_minute
      @zone = ActiveSupport::TimeZone[timezone.to_s] || Time.zone
    end

    def open?(time)
      local = time.in_time_zone(@zone)
      minute = (local.hour * 60) + local.min
      @days.include?(local.wday) && minute >= @start && minute < @finish
    end

    def next_open_at(time)
      return time if open?(time)

      local = time.in_time_zone(@zone)
      8.times do |offset|
        day = local.to_date + offset
        next unless @days.include?(day.wday)

        opening = @zone.local(day.year, day.month, day.day) + @start.minutes
        return opening if opening > local
      end
      raise ArgumentError, "Janela de envio sem dias"
    end
  end
end
