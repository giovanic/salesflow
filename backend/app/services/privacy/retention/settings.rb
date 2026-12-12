module Privacy
  module Retention
    # Prazos que a organização escolhe (`organizations.settings["retention"]`). Nulo = desligado. A anonimização
    # automática de contatos é irreversível: ligar (ou encurtar o prazo) exige confirmar o aviso.
    class Settings
      RANGES = { ai_results_days: 30..365, message_bodies_months: 6..60, inactive_contacts_months: 12..60 }.freeze
      DEFAULTS = { ai_results_days: 90, message_bodies_months: nil, inactive_contacts_months: nil }.freeze
      REQUIRED = %i[ai_results_days].freeze

      def initialize(organization)
        @organization = organization
        @data = (organization.settings || {}).fetch("retention", {})
      end

      def to_h = DEFAULTS.to_h { |key, default| [ key, @data.fetch(key.to_s, default) ] }

      RANGES.each_key { |key| define_method(key) { to_h[key] } }

      def update!(attrs, actor: Current.user)
        attrs = attrs.to_h.symbolize_keys
        values = to_h.merge(RANGES.keys.select { |key| attrs.key?(key) }.index_with { |key| cast(key, attrs[key]) })
        changes = values.reject { |key, value| value == to_h[key] }.to_h { |key, value| [ key, [ to_h[key], value ] ] }
        return self if changes.empty?

        confirm!(changes[:inactive_contacts_months], attrs[:accept])
        @organization.transaction do
          @organization.update!(settings: (@organization.settings || {}).merge("retention" => values.stringify_keys))
          AuditLog.record!("privacy.retention_changed", auditable: @organization, changeset: changes,
            metadata: { "by" => actor&.id }.compact)
        end
        @data = values.stringify_keys
        self
      end

      private

      def confirm!(change, accept)
        return if change.nil?

        before, after = change
        return if after.nil? || (before && after >= before) || ActiveModel::Type::Boolean.new.cast(accept)

        raise ApplicationError::BusinessRule.new("Confirme o aviso: a anonimização automática não pode ser desfeita",
          code: "confirmation_required")
      end

      def cast(key, raw)
        return nil if raw.blank? && REQUIRED.exclude?(key)

        value = Integer(raw, exception: false)
        return value if value && RANGES[key].cover?(value)

        @organization.errors.add(key, "deve estar entre #{RANGES[key].min} e #{RANGES[key].max}")
        raise ActiveRecord::RecordInvalid, @organization
      end
    end
  end
end
