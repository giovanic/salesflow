# Tags livres por organização em empresas, contatos e leads.
module Taggable
  extend ActiveSupport::Concern

  MAX_TAGS = 20

  included do
    has_many :taggings, as: :taggable, dependent: :delete_all
    has_many :tags, -> { order(:name) }, through: :taggings

    scope :tagged_with, ->(tag_id) {
      where(id: Tagging.where(taggable_type: name, tag_id: tag_id).select(:taggable_id))
    }
  end

  # Substitui as tags pelo conjunto de nomes informado, criando as que ainda não existem.
  def replace_tags!(names, track: true)
    names = Array(names).map { |name| name.to_s.squish }.compact_blank.uniq(&:downcase)
    raise ApplicationError::BusinessRule, "Use no máximo #{MAX_TAGS} tags por registro" if names.size > MAX_TAGS

    before = tags.map(&:name).sort
    new_tags = names.map { |name| Tag.find_or_create_by_name!(name) }
    self.tags = new_tags
    after = new_tags.map(&:name).sort
    record_history!("tags_changed", { "tags" => [ before, after ] }) if track && before != after
  end
end
