module Crm
  # Base dos cadastros do CRM: atribui os campos permitidos, grava e substitui as tags
  # (quando `tags` vem nos atributos) na mesma transação. O histórico é gravado pelo modelo.
  class SaveRecord < ApplicationService
    def initialize(record:, attributes:)
      @record = record
      @attributes = attributes.to_h.deep_symbolize_keys
    end

    def call
      new_record = @record.new_record?
      @record.assign_attributes(@attributes.slice(*self.class::ATTRIBUTES))
      @record.created_by ||= Current.user if new_record

      transaction do
        before_save
        @record.save!
        @record.replace_tags!(@attributes[:tags], track: !new_record) if @attributes.key?(:tags)
      end
      @record
    end

    private

    def before_save; end
  end
end
