module Pipeline
  # Exclui uma etapa. Se houver leads nela, eles são movidos para `move_to` (obrigatório nesse caso),
  # com registro no histórico de cada lead.
  class DestroyStage < ApplicationService
    def initialize(stage:, move_to_id: nil)
      @stage = stage
      @move_to_id = move_to_id.presence
    end

    def call
      transaction do
        @stage.lock!
        move_leads! if @stage.leads.exists?
        @stage.destroy!
        if PipelineStage.where(kind: "open").none?
          raise ApplicationError::BusinessRule, "O pipeline precisa de ao menos uma etapa em andamento"
        end

        AuditLog.record!("pipeline_stage.deleted", auditable: @stage,
          changeset: { name: @stage.name, moved_to: @target&.name }.compact)
      end
    end

    private

    def move_leads!
      raise ApplicationError::BusinessRule, "Escolha para qual etapa mover os leads desta etapa" unless @move_to_id

      @target = PipelineStage.find(@move_to_id)
      raise ApplicationError::BusinessRule, "Escolha uma etapa diferente da excluída" if @target.id == @stage.id
      if @target.lost? && !@stage.lost?
        raise ApplicationError::BusinessRule, "Leads só podem ser movidos para uma etapa de descarte a partir de outra"
      end

      @stage.leads.find_each { |lead| lead.update!(pipeline_stage: @target) }
    end
  end
end
