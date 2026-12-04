module Api
  module V1
    class PipelineStagesController < ApplicationController
      before_action :require_organization!

      # Etapas em ordem, com quantidade e valor estimado dos leads que a pessoa pode ver.
      def index
        authorize PipelineStage
        render_data(PipelineStageSerializer.many(policy_scope(PipelineStage).ordered, stats: stats))
      end

      def create
        authorize PipelineStage
        stage = Pipeline::SaveStage.call(stage: PipelineStage.new, attributes: stage_params)
        render_data(PipelineStageSerializer.one(stage), status: :created)
      end

      def update
        stage = find_stage
        authorize stage
        Pipeline::SaveStage.call(stage: stage, attributes: stage_params)
        render_data(PipelineStageSerializer.one(stage))
      end

      def destroy
        stage = find_stage
        authorize stage
        Pipeline::DestroyStage.call(stage: stage, move_to_id: params[:move_to_id])
        head :no_content
      end

      def reorder
        authorize PipelineStage
        stages = Pipeline::Reorder.call(ids: params.require(:ids))
        render_data(PipelineStageSerializer.many(stages, stats: stats))
      end

      private

      def find_stage = policy_scope(PipelineStage).find(params[:id])

      def stage_params = params.permit(*Pipeline::SaveStage::ATTRIBUTES)

      def stats
        rows = policy_scope(Lead).group(:pipeline_stage_id).pluck(:pipeline_stage_id, Arel.sql("COUNT(*)"),
          Arel.sql("COALESCE(SUM(estimated_value), 0)"))
        rows.to_h { |id, count, value| [ id, { count: count, value: value.to_f } ] }
      end
    end
  end
end
