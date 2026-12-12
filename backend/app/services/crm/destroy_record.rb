module Crm
  # Exclusão de empresa, contato ou lead, registrada na auditoria (o histórico do registro some com ele).
  # Contato é pessoa (LGPD): a auditoria guarda só o id, sem o nome.
  class DestroyRecord < ApplicationService
    def initialize(record:)
      @record = record
    end

    def call
      changeset = @record.is_a?(Contact) ? {} : { name: @record.respond_to?(:display_name) ? @record.display_name : @record.name }
      transaction do
        @record.destroy!
        AuditLog.record!("#{@record.model_name.element}.deleted", auditable: @record, changeset: changeset)
      end
    end
  end
end
