module Cadences
  # Cria ou altera uma cadência. `steps` (quando presente) substitui a lista inteira na ordem recebida:
  # passos com `id` são atualizados, os novos criados e os ausentes removidos. Cadência em uso por campanha
  # iniciada não muda os passos (duplique para criar outra versão).
  class Save < ApplicationService
    ATTRIBUTES = %i[name description status send_days send_start_minute send_end_minute stop_on_meeting].freeze
    STEP_ATTRIBUTES = %i[kind wait_minutes subject body template_name template_language reply_in_thread].freeze

    def initialize(cadence:, attributes:)
      @cadence = cadence
      @attributes = attributes.to_h.deep_symbolize_keys
    end

    def call
      @cadence.assign_attributes(@attributes.slice(*ATTRIBUTES))
      @cadence.created_by ||= Current.user if @cadence.new_record?

      transaction do
        @cadence.save!
        replace_steps(@attributes[:steps]) if @attributes.key?(:steps)
        validate_structure!
      end
      @cadence.reload
    end

    private

    def replace_steps(incoming)
      incoming = Array(incoming).map { |step| step.to_h.symbolize_keys }
      if @cadence.locked? && changed_steps?(incoming)
        raise ApplicationError::BusinessRule, "A cadência está em uso por campanha iniciada; duplique para mudar os passos"
      end
      raise ApplicationError::BusinessRule, "Até #{Cadence::MAX_STEPS} passos por cadência" if incoming.size > Cadence::MAX_STEPS

      existing = @cadence.steps.reload.index_by(&:id)
      incoming.each.with_index(1) do |attributes, position|
        step = existing.delete(attributes[:id]) || @cadence.steps.build
        step.assign_attributes(attributes.slice(*STEP_ATTRIBUTES).merge(position: position,
          template_params: Array(attributes[:template_params]).map(&:to_s)))
        step.save!
      end
      CadenceStep.where(id: existing.keys).delete_all
      @cadence.steps.reset
    end

    def changed_steps?(incoming)
      current = @cadence.steps.map { |step| comparable(step.attributes.symbolize_keys) }
      current != incoming.map { |step| comparable(step) }
    end

    def comparable(step)
      step.slice(*STEP_ATTRIBUTES).transform_values { |value| value.is_a?(String) ? value.strip.presence : value }
        .merge(wait_minutes: step[:wait_minutes].to_i, reply_in_thread: ActiveModel::Type::Boolean.new.cast(step[:reply_in_thread]) || false,
          template_params: Array(step[:template_params]).map(&:to_s))
    end

    def validate_structure!
      steps = @cadence.steps.reload
      if @cadence.status == "active" && steps.empty?
        raise ApplicationError::BusinessRule, "Adicione ao menos um passo antes de ativar a cadência"
      end

      steps.each_with_index do |step, index|
        next unless step.kind == "email" && step.reply_in_thread
        next if steps.first(index).any? { |previous| previous.kind == "email" }

        raise ApplicationError::BusinessRule, "Passo #{step.position}: responder na mesma conversa exige um e-mail antes"
      end
    end
  end
end
