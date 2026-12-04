module Pipeline
  class SaveStage < ApplicationService
    ATTRIBUTES = %i[name kind color].freeze

    def initialize(stage:, attributes:)
      @stage = stage
      @attributes = attributes.to_h.symbolize_keys.slice(*ATTRIBUTES)
    end

    def call
      new_record = @stage.new_record?
      @stage.assign_attributes(@attributes)
      @stage.position ||= (PipelineStage.maximum(:position) || -1) + 1
      changes = @stage.changes.slice("name", "kind", "color")

      transaction do
        @stage.save!
        ensure_open_stage_remains!
        AuditLog.record!(new_record ? "pipeline_stage.created" : "pipeline_stage.updated",
          auditable: @stage, changeset: changes)
      end
      @stage
    end

    private

    def ensure_open_stage_remains!
      return if PipelineStage.exists?(kind: "open")

      raise ApplicationError::BusinessRule, "O pipeline precisa de ao menos uma etapa em andamento"
    end
  end
end
