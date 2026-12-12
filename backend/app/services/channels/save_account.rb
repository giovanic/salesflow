module Channels
  # Cria ou altera uma conta de canal. Senhas e tokens só são trocados quando vêm preenchidos;
  # editar sem mandá-los mantém os atuais. A auditoria nunca recebe credenciais.
  class SaveAccount < ApplicationService
    ATTRIBUTES = %i[channel provider name user_id default daily_limit status].freeze
    SECRETS = %i[smtp_password imap_password access_token app_secret].freeze
    SETTINGS = %w[from_address from_name signature smtp_host smtp_port smtp_username imap_host imap_port
                  imap_username phone_number_id waba_id display_phone].freeze

    def initialize(account:, attributes:)
      @account = account
      @attributes = attributes.to_h.deep_symbolize_keys
    end

    def call
      new_record = @account.new_record?
      attributes = @attributes.slice(*ATTRIBUTES)
      # Canal e provedor são definidos na criação.
      attributes = attributes.except(:channel, :provider) unless new_record
      @account.assign_attributes(attributes)
      merge_settings
      merge_secrets

      transaction do
        Plans::Limits.current.check!(:integrations) if new_record
        changes = audited_changes
        @account.save!
        AuditLog.record!(new_record ? "channel_account.created" : "channel_account.updated",
          auditable: @account, changeset: changes)
      end
      @account
    end

    private

    def merge_settings
      return unless @attributes.key?(:settings)

      incoming = @attributes[:settings].to_h.stringify_keys.slice(*SETTINGS)
      @account.settings = @account.settings.to_h.merge(incoming)
    end

    def merge_secrets
      secrets = @attributes.slice(*SECRETS).compact_blank.transform_keys(&:to_s)
      @account.credentials = @account.credentials.merge(secrets) if secrets.any?
    end

    def audited_changes
      changes = @account.changes_to_save.except("credentials", "updated_at", "created_at", "webhook_token",
        "verify_token")
      changes["credentials"] = "alteradas" if @account.will_save_change_to_credentials?
      changes
    end
  end
end
