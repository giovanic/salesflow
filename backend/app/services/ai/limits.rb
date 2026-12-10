module Ai
  # Limites de consumo, verificados ao criar o pedido (spec §1). O mensal soma o gasto do mês e as reservas em
  # aberto, com a linha da organização travada: dois pedidos simultâneos não furam o limite. O diário conta os
  # pedidos de hoje da pessoa (reaproveitados não contam). Precisa rodar dentro de uma transação.
  module Limits
    module_function

    def reserve!(organization:, user:, micros:)
      organization.lock!
      settings = Settings.new(organization)
      zone = ActiveSupport::TimeZone[organization.timezone]
      check_monthly!(organization, settings, zone, micros)
      check_daily!(user, settings, zone)
    end

    def check_monthly!(organization, settings, zone, micros)
      limit = settings.monthly_credit_limit * AiRequest::MICROS_PER_CREDIT
      month = AiRequest.in_month(organization, zone.today)
      used = month.sum(:cost_micros) + AiRequest.open.sum(:reserved_micros)
      return if used < limit && used + micros <= limit

      exceeded!("O limite de IA da organização neste mês acabou", "monthly", zone.today.next_month.beginning_of_month, zone)
    end

    def check_daily!(user, settings, zone)
      return if requests_today(user, zone) < settings.user_daily_limit

      exceeded!("Você atingiu o limite diário de pedidos à IA", "daily", zone.today + 1, zone)
    end

    # Pedidos da pessoa hoje (fuso da organização) que contam para o limite diário.
    def requests_today(user, zone) = AiRequest.charged.where(user_id: user.id, created_at: zone.now.beginning_of_day..).count

    def exceeded!(message, limit, resets_on, zone)
      raise ApplicationError::BusinessRule.new(message, code: "ai_limit_reached",
        details: { limit: limit, resets_at: zone.local(resets_on.year, resets_on.month, resets_on.day).iso8601 })
    end
  end
end
