module Ai
  # Configuração da IA na organização (`organizations.settings["ai"]`): ligada ou não, quem ligou e os limites.
  # Ligar exige o aceite do aviso sobre o envio de dados ao provedor. Mudanças vão para a auditoria.
  class Settings
    def initialize(organization)
      @organization = organization
      @data = (organization.settings || {}).fetch("ai", {})
    end

    def enabled? = @data["enabled"] == true
    # O teto é o menor entre o do plano e o da plataforma; mudar para um plano menor já vale para o limite salvo.
    def monthly_credit_max = [ Config.monthly_credits_max, @organization.plan_details.ai_credits ].compact.min
    def monthly_credit_limit = [ @data.fetch("monthly_credit_limit", Config.monthly_credits_default), monthly_credit_max ].min
    def user_daily_limit = @data.fetch("user_daily_limit", Config.user_daily_limit_default)

    def to_h
      {
        enabled: enabled?, enabled_at: @data["enabled_at"], enabled_by_id: @data["enabled_by_id"],
        monthly_credit_limit: monthly_credit_limit, user_daily_limit: user_daily_limit
      }
    end

    def update!(attrs, actor:)
      attrs = attrs.to_h.symbolize_keys
      changes = {}
      enable = attrs.key?(:enabled) ? ActiveModel::Type::Boolean.new.cast(attrs[:enabled]) : enabled?
      if enable && !enabled?
        unless ActiveModel::Type::Boolean.new.cast(attrs[:accept_terms])
          raise ApplicationError::BusinessRule.new("Para ligar a IA, aceite o aviso sobre o envio de dados ao provedor",
            code: "terms_required")
        end
      end

      limits = {}
      limits["monthly_credit_limit"] = integer(attrs, :monthly_credit_limit, 1..monthly_credit_max) if attrs.key?(:monthly_credit_limit)
      limits["user_daily_limit"] = integer(attrs, :user_daily_limit, 1..10_000) if attrs.key?(:user_daily_limit)
      limits.each { |key, value| changes[key] = [ public_send(key), value ] if public_send(key) != value }

      data = @data.merge(limits)
      if enable != enabled?
        data["enabled"] = enable
        data.merge!("enabled_at" => Time.current.iso8601, "enabled_by_id" => actor.id) if enable
      end

      @organization.transaction do
        @organization.update!(settings: (@organization.settings || {}).merge("ai" => data))
        AuditLog.record!(enable ? "ai.enabled" : "ai.disabled", auditable: @organization) if enable != enabled?
        AuditLog.record!("ai.limits_changed", auditable: @organization, changeset: changes) if changes.any?
      end
      @data = data
      self
    end

    private

    def integer(attrs, key, range)
      value = Integer(attrs[key], exception: false)
      return value if value && range.cover?(value)

      @organization.errors.add(key, "deve estar entre #{range.min} e #{range.max}")
      raise ActiveRecord::RecordInvalid, @organization
    end
  end
end
