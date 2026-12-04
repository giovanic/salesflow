# Serializers simples (sem gem): `one` para um registro, `many` para coleções.
class ApplicationSerializer
  def self.one(record, **context) = record && new(record, **context).as_json
  def self.many(records, **context) = records.map { |record| one(record, **context) }

  attr_reader :record, :context

  def initialize(record, **context)
    @record = record
    @context = context
  end

  private

  def time(value) = value&.iso8601
end
