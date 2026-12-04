class TagSerializer < ApplicationSerializer
  def self.refs(tags) = tags.map { |tag| { id: tag.id, name: tag.name, color: tag.color } }

  def as_json
    { id: record.id, name: record.name, color: record.color, usage_count: context[:usage]&.fetch(record.id, 0) }.compact
  end
end
