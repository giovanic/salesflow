module Crm
  # Exclusão de empresa, contato ou lead, registrada na auditoria (o histórico do registro some com ele).
  class DestroyRecord < ApplicationService
    def initialize(record:)
      @record = record
    end

    def call
      name = @record.respond_to?(:display_name) ? @record.display_name : @record.name
      transaction do
        @record.destroy!
        AuditLog.record!("#{@record.model_name.element}.deleted", auditable: @record, changeset: { name: name })
      end
    end
  end
end
