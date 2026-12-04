# Evento imutável da linha do tempo de um registro do CRM (ver TracksHistory).
class HistoryEvent < ApplicationRecord
  acts_as_tenant :organization

  belongs_to :subject, polymorphic: true
  belongs_to :actor, class_name: "User", optional: true

  validates :action, presence: true

  before_update { raise ActiveRecord::ReadOnlyRecord, "o histórico é imutável" }

  scope :recent, -> { order(created_at: :desc, id: :desc) }
end
