module Campaigns
  # Cria ou altera uma campanha. A cadência só troca enquanto a campanha está em rascunho; cadência
  # arquivada não é aceita.
  class Save < ApplicationService
    ATTRIBUTES = %i[name description cadence_id].freeze

    def initialize(campaign:, attributes:)
      @campaign = campaign
      @attributes = attributes.to_h.symbolize_keys.slice(*ATTRIBUTES)
    end

    def call
      assign_cadence if @attributes.key?(:cadence_id)
      @campaign.assign_attributes(@attributes.except(:cadence_id))
      if @campaign.new_record?
        @campaign.owner ||= Current.user
        @campaign.created_by ||= Current.user
      end
      @campaign.save!
      @campaign
    end

    private

    def assign_cadence
      cadence = Cadence.find(@attributes[:cadence_id])
      return if cadence.id == @campaign.cadence_id

      raise ApplicationError::BusinessRule, "A cadência só muda com a campanha em rascunho" unless @campaign.draft?
      raise ApplicationError::BusinessRule, "Escolha uma cadência que não esteja arquivada" if cadence.status == "archived"

      @campaign.cadence = cadence
    end
  end
end
