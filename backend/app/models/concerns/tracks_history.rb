# Histórico por registro (linha do tempo do CRM). Grava, na mesma transação, a criação e as
# alterações dos atributos declarados em `tracks_history`. Referências (`*_id`) viram nomes legíveis.
module TracksHistory
  extend ActiveSupport::Concern

  included do
    has_many :history_events, as: :subject, dependent: :delete_all
    class_attribute :tracked_attributes, instance_writer: false, default: []

    after_create { record_history!("created", metadata: history_metadata_for("created")) }
    after_update :record_tracked_changes
  end

  class_methods do
    def tracks_history(*attributes)
      self.tracked_attributes = attributes.map(&:to_s)
    end
  end

  def record_history!(action, changeset = {}, metadata: {})
    metadata = metadata.merge("import_id" => Current.data_import.id) if Current.data_import
    history_events.create!(action: action, changeset: changeset, metadata: metadata, actor: Current.user)
  end

  # Metadados extras de um evento (sobrescrito pelos modelos; ver Lead).
  def history_metadata_for(_action) = {}

  private

  def record_tracked_changes
    changes = saved_changes.slice(*tracked_attributes)
    return if changes.empty?

    readable = changes.to_h do |attribute, (before, after)|
      next [ attribute, [ before, after ] ] unless attribute.end_with?("_id")

      association = attribute.delete_suffix("_id")
      [ association, [ history_label(association, before), history_label(association, after) ] ]
    end
    record_history!("updated", readable)
  end

  def history_label(association, id)
    return if id.nil?

    klass = self.class.reflect_on_association(association)&.klass
    record = klass&.find_by(id: id)
    record.respond_to?(:name) ? record.name : id
  end
end
