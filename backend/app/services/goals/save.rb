module Goals
  # Cria uma meta ou altera o alvo de uma existente (indicador, período e pessoa/equipe não mudam).
  class Save < ApplicationService
    CREATE_ATTRIBUTES = %i[metric period starts_on target user_id team_id].freeze
    UPDATE_ATTRIBUTES = %i[target].freeze

    def initialize(goal:, attributes:)
      @goal = goal
      @attributes = attributes.to_h.symbolize_keys
    end

    def call
      allowed = @goal.new_record? ? CREATE_ATTRIBUTES : UPDATE_ATTRIBUTES
      @goal.assign_attributes(@attributes.slice(*allowed))
      @goal.created_by ||= Current.user
      @goal.save!
      @goal
    end
  end
end
