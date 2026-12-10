module Ai
  # Consumo de IA de um mês no fuso da organização (spec §5): créditos usados e limite, e por recurso e por pessoa os
  # pedidos e créditos (reaproveitados contam como pedido, com custo zero), % útil entre os avaliados e % usados entre
  # os que deram resultado. `user`: quem pergunta (para o limite diário dela). `mine_only`: só os pedidos dela, sem os
  # números da organização.
  class Usage < ApplicationService
    def initialize(organization:, month:, user: nil, mine_only: false)
      @organization = organization
      @month = month
      @user = user
      @mine_only = mine_only
    end

    def call
      settings = Settings.new(@organization)
      scope = AiRequest.in_month(@organization, @month)
      scope = scope.where(user_id: @user&.id) if @mine_only
      {
        month: @month.strftime("%Y-%m"), credits_used: credits(scope.sum(:cost_micros)),
        credits_reserved: @mine_only ? nil : credits(AiRequest.open.sum(:reserved_micros)),
        credit_limit: @mine_only ? nil : settings.monthly_credit_limit,
        by_feature: by_feature(scope), by_user: by_user(scope), me: @user && me(settings)
      }
    end

    private

    def credits(micros) = (micros / AiRequest::MICROS_PER_CREDIT.to_f).round(2)
    def rate(part, total) = total.zero? ? nil : (part.to_f / total).round(2)

    def by_feature(scope)
      columns = [ "COUNT(*)", "COALESCE(SUM(cost_micros), 0)", "COUNT(feedback)", "COUNT(*) FILTER (WHERE feedback = 'useful')",
                  "COUNT(applied_at)", "COUNT(*) FILTER (WHERE status = 'succeeded')" ].map { Arel.sql(_1) }
      scope.group(:feature).order(:feature).pluck(:feature, *columns).map do |feature, requests, micros, rated, useful, applied, succeeded|
        { feature: feature, requests: requests, credits: credits(micros), rated: rated,
          useful_rate: rate(useful, rated), applied_rate: rate(applied, succeeded) }
      end
    end

    def by_user(scope)
      rows = scope.group(:user_id).pluck(:user_id, Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(cost_micros), 0)"))
      names = User.where(id: rows.map(&:first).compact).pluck(:id, :name).to_h
      rows.map { |id, requests, micros| { user: id && { id: id, name: names[id] }, requests: requests, credits: credits(micros) } }
        .sort_by { [ -_1[:credits], _1.dig(:user, :name).to_s.downcase ] }
    end

    def me(settings)
      zone = ActiveSupport::TimeZone[@organization.timezone]
      { requests_today: Limits.requests_today(@user, zone), daily_limit: settings.user_daily_limit }
    end
  end
end
