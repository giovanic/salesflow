module Pipeline
  class Reorder < ApplicationService
    def initialize(ids:)
      @ids = Array(ids).map(&:to_s)
    end

    def call
      transaction do
        stages = PipelineStage.lock.to_a
        unless @ids.sort == stages.map(&:id).sort
          raise ApplicationError::BusinessRule, "Informe a nova ordem com todas as etapas do pipeline"
        end

        by_id = stages.index_by(&:id)
        @ids.each_with_index { |id, position| by_id[id].update!(position: position) }
        AuditLog.record!("pipeline_stage.reordered", changeset: { order: @ids.map { by_id[_1].name } })
      end
      PipelineStage.ordered
    end
  end
end
