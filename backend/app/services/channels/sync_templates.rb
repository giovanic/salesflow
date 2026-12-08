module Channels
  # Lê os modelos aprovados da conta de WhatsApp e guarda em settings["templates"].
  class SyncTemplates < ApplicationService
    def initialize(account:)
      @account = account
    end

    def call
      raise ApplicationError::BusinessRule, "Só contas de WhatsApp têm modelos" unless @account.channel == "whatsapp"

      templates = @account.adapter.sync_templates
      @account.update!(settings: @account.settings.to_h.merge("templates" => templates,
        "templates_synced_at" => Time.current.iso8601))
      @account
    rescue Errors::Base => e
      raise ApplicationError::BusinessRule, "Não foi possível ler os modelos: #{e.message}"
    end
  end
end
