module Channels
  # Testa a conexão com o provedor e grava o resultado na conta. Sucesso reativa uma conta em erro
  # (a fila dela volta a sair na próxima varredura). Fica na auditoria.
  class TestConnection < ApplicationService
    def initialize(account:)
      @account = account
    end

    def call
      begin
        @account.adapter.test_connection
        @account.assign_attributes(status: "active", status_message: nil)
      rescue Errors::Base => e
        @account.assign_attributes(status: "error", status_message: e.message.to_s.truncate(500))
      end
      @account.last_checked_at = Time.current
      transaction do
        @account.save!
        AuditLog.record!("channel_account.tested", auditable: @account,
          metadata: { "status" => @account.status, "message" => @account.status_message }.compact)
      end
      @account
    end
  end
end
