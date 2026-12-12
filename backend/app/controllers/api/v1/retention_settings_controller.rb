module Api
  module V1
    # Prazos de retenção da organização, com a prévia do que a próxima execução faria. `?inactive_contacts_months=`,
    # `?message_bodies_months=` e `?ai_results_days=` mostram a prévia de valores ainda não salvos.
    class RetentionSettingsController < ApplicationController
      KEYS = Privacy::Retention::Settings::RANGES.keys.freeze

      before_action :require_organization!

      def show
        authorize :retention_settings, :show?
        render_data(payload(Privacy::Retention::Settings.new(preview_organization).to_h, preview_organization))
      end

      def update
        authorize :retention_settings, :update?
        settings = Privacy::Retention::Settings.new(Current.organization).update!(params.permit(*KEYS, :accept))
        render_data(payload(settings.to_h, Current.organization))
      end

      private

      def payload(values, organization)
        values.merge(fixed: Privacy::Retention::Rules::FIXED, preview: Privacy::Retention::Rules.new(organization).preview)
      end

      # Cópia em memória da organização com os valores da tela: nada é gravado.
      def preview_organization
        @preview_organization ||= begin
          draft = params.permit(*KEYS).to_h.filter_map do |key, raw|
            value = Integer(raw, exception: false)
            [ key, value ] if raw.blank? || (value && Privacy::Retention::Settings::RANGES[key.to_sym].cover?(value))
          end
          draft = draft.to_h.reject { |key, value| value.nil? && Privacy::Retention::Settings::REQUIRED.include?(key.to_sym) }
          current = Privacy::Retention::Settings.new(Current.organization).to_h.stringify_keys
          Current.organization.dup.tap do |copy|
            copy.id = Current.organization.id
            copy.settings = (Current.organization.settings || {}).merge("retention" => current.merge(draft))
          end
        end
      end
    end
  end
end
