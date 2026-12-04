module Exports
  class Create < ApplicationService
    QUERIES = Generate::QUERIES

    def initialize(actor:, resource:, filters:)
      @actor = actor
      @resource = resource.to_s
      @filters = filters
    end

    def call
      query = QUERIES[@resource] or raise ApplicationError::BusinessRule, "Recurso de exportação inválido"
      export = DataExport.new(resource: @resource, user: @actor.user, filters: query.permitted(@filters))
      export.save!
      AuditLog.record!("data_export.requested", auditable: export,
        changeset: { resource: export.resource, filters: export.filters })
      DataExportJob.perform_later(export.organization_id, export.id)
      export
    end
  end
end
