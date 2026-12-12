# Registro imutável de ações relevantes. Leitura sempre filtrada pela organização (ver AuditLogPolicy).
class AuditLog < ApplicationRecord
  belongs_to :organization, optional: true
  belongs_to :actor, class_name: "User", optional: true
  belongs_to :auditable, polymorphic: true, optional: true

  validates :action, presence: true

  before_update { raise ActiveRecord::ReadOnlyRecord, "audit logs são imutáveis" }
  before_destroy { throw :abort unless destroyed_by_association }

  scope :recent, -> { order(created_at: :desc) }

  def self.record!(action, auditable: nil, organization: Current.organization, changeset: {}, metadata: {})
    attributes = { action: action, auditable: auditable, organization: organization, actor: Current.user,
      changeset: changeset, metadata: metadata, ip_address: Current.ip_address, request_id: Current.request_id }
    # Entrada, cadastro e convite aceito gravam sem organização ativa: o banco (RLS) recusaria a linha.
    ActsAsTenant.without_tenant { create!(attributes) }
  end
end
