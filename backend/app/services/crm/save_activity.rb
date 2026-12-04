module Crm
  class SaveActivity < ApplicationService
    ATTRIBUTES = %i[kind subject body outcome occurred_at due_at].freeze
    REFERENCES = %i[lead_id contact_id company_id].freeze

    def initialize(activity:, attributes:)
      @activity = activity
      @attributes = attributes.to_h.symbolize_keys
    end

    def call
      attributes = @attributes.slice(*ATTRIBUTES)
      # O vínculo é definido na criação e não muda depois.
      attributes.merge!(@attributes.slice(*REFERENCES)) if @activity.new_record?
      @activity.assign_attributes(attributes)
      @activity.user ||= Current.user
      apply_completion
      @activity.save!
      @activity
    end

    private

    def apply_completion
      return unless @attributes.key?(:completed)

      completed = ActiveModel::Type::Boolean.new.cast(@attributes[:completed])
      @activity.completed_at = completed ? (@activity.completed_at || Time.current) : nil
    end
  end
end
