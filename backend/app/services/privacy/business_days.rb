module Privacy
  # Soma dias úteis (segunda a sexta). Feriados não são descontados: o prazo mostrado nunca passa do legal.
  module BusinessDays
    def self.add(date, count)
      count.times do
        date += 1
        date += 1 while date.on_weekend?
      end
      date
    end
  end
end
