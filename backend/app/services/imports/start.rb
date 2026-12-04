module Imports
  # Põe a importação na fila. Só uma vez: a linha é travada e o status precisa ser "pending".
  class Start < ApplicationService
    def initialize(import:)
      @import = import
    end

    def call
      @import.with_lock do
        raise ApplicationError::Conflict, "Esta importação já foi iniciada" unless @import.pending?

        Readiness.validate!(@import)
        @import.update!(status: "queued")
        AuditLog.record!("data_import.started", auditable: @import,
          changeset: { kind: @import.kind, filename: @import.filename })
      end
      DataImportJob.perform_later(@import.organization_id, @import.id)
      @import
    end
  end
end
