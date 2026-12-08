module Cadences
  # Copia a cadência (janela e passos) como rascunho: é o caminho para mudar os passos de uma cadência
  # já usada por campanha.
  class Duplicate < ApplicationService
    COPIED = %w[description send_days send_start_minute send_end_minute stop_on_meeting].freeze

    def initialize(cadence:)
      @cadence = cadence
    end

    def call
      transaction do
        copy = Cadence.create!(@cadence.attributes.slice(*COPIED).merge(
          name: "#{@cadence.name.truncate(110)} (cópia)", status: "draft", created_by: Current.user
        ))
        @cadence.steps.each do |step|
          copy.steps.create!(step.attributes.except("id", "cadence_id", "organization_id", "created_at", "updated_at"))
        end
        copy.reload
      end
    end
  end
end
