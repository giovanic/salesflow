module Organizations
  # Cria a organização com as funções padrão, o pipeline padrão e o criador como proprietário.
  class Create < ApplicationService
    ATTRIBUTES = %i[name document segment company_size timezone].freeze

    def initialize(user:, attributes:)
      @user = user
      @attributes = attributes.to_h.symbolize_keys.slice(*ATTRIBUTES).compact_blank
    end

    def call
      transaction do
        organization = Organization.create!(@attributes)
        ActsAsTenant.with_tenant(organization) do
          roles = Permissions::SYSTEM_ROLES.map do |key, definition|
            Role.create!(key: key, system: true, **definition)
          end
          Membership.create!(user: @user, role: roles.find(&:owner?))
          PipelineStage.create_defaults!
          AuditLog.record!("organization.created", auditable: organization, organization: organization)
        end
        organization
      end
    end
  end
end
