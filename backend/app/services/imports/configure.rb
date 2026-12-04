module Imports
  # Grava o mapeamento de colunas e as opções e devolve a pré-visualização das primeiras linhas.
  class Configure < ApplicationService
    PREVIEW_SIZE = 20

    def initialize(actor:, import:, mapping:, options:)
      @actor = actor
      @import = import
      @mapping = mapping
      @options = (options || {}).to_h.stringify_keys
    end

    def call
      raise ApplicationError::Conflict, "Esta importação já foi iniciada" unless @import.pending?

      @import.update!(mapping: normalized_mapping, options: normalized_options)
      Readiness.validate!(@import)
      Run.new(@import).preview(PREVIEW_SIZE)
    end

    private

    def normalized_mapping
      mapping = Array(@mapping).map(&:presence).first(@import.headers.size)
      mapping += [ nil ] * (@import.headers.size - mapping.size)
      allowed = Fields.for(@import.kind).keys
      unknown = mapping.compact - allowed
      invalid!(:mapping, "contém campos desconhecidos: #{unknown.join(', ')}") if unknown.any?
      repeated = mapping.compact.tally.select { |_, count| count > 1 }.keys
      invalid!(:mapping, "usa o mesmo campo em mais de uma coluna: #{repeated.join(', ')}") if repeated.any?
      ensure_can_assign! if mapping.include?("owner_email")
      mapping
    end

    def normalized_options
      options = {
        "duplicate_strategy" => @options["duplicate_strategy"].presence || "skip",
        "source" => @options["source"].to_s.squish.first(160).presence,
        "tags" => Array(@options["tags"]).map { _1.to_s.squish }.compact_blank.uniq.first(Taggable::MAX_TAGS),
        "legal_basis" => @options["legal_basis"].presence
      }
      unless DataImport::DUPLICATE_STRATEGIES.include?(options["duplicate_strategy"])
        invalid!(:duplicate_strategy, "deve ser skip ou update")
      end
      options.merge!(lead_options) if @import.kind == "leads"
      options.compact
    end

    def lead_options
      owner_id = @options["owner_id"].presence
      auto_assign = ActiveModel::Type::Boolean.new.cast(@options["auto_assign"]) || nil
      if auto_assign
        invalid!(:auto_assign, "não pode ser usada junto com um responsável padrão") if owner_id
        ensure_can_assign!
      end
      if owner_id
        invalid!(:owner_id, "precisa ser um membro ativo") unless Membership.active.exists?(user_id: owner_id)
        ensure_can_assign! unless owner_id == @actor.user_id
      end
      stage_id = @options["pipeline_stage_id"].presence
      invalid!(:pipeline_stage_id, "deve ser uma etapa em andamento") if stage_id && !PipelineStage.find(stage_id).open?
      { "owner_id" => owner_id, "auto_assign" => auto_assign, "pipeline_stage_id" => stage_id }
    end

    def ensure_can_assign!
      return if @actor.can?("leads.assign")

      raise ApplicationError::Forbidden.new("Você não tem permissão para definir o responsável dos leads",
        details: { missing_permissions: [ "leads.assign" ] })
    end

    def invalid!(field, message)
      raise ApplicationError.new("#{field.to_s.humanize} #{message}", code: "validation_failed",
        details: { field => [ message ] })
    end
  end
end
