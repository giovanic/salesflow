# Base de todo job que toca dados de uma organização.
#
# Contrato: o primeiro argumento é sempre o organization_id. O job roda com esse tenant
# ativo (acts_as_tenant), então qualquer registro de outra organização é invisível
# (RecordNotFound). Enfileirar com organization_id diferente do tenant atual é erro.
class TenantJob < ApplicationJob
  class OrganizationMismatch < StandardError; end
  class OrganizationUnavailable < StandardError; end

  before_enqueue do |job|
    organization_id = job.arguments.first
    raise ArgumentError, "#{job.class.name} exige organization_id como primeiro argumento" if organization_id.blank?

    current = ActsAsTenant.current_tenant
    if current && current.id != organization_id
      raise OrganizationMismatch, "#{job.class.name} enfileirado para outra organização"
    end
  end

  around_perform do |job, block|
    organization = Organization.find(job.arguments.first)
    raise OrganizationUnavailable, "Organização #{organization.id} suspensa" unless organization.active?

    ActsAsTenant.with_tenant(organization) do
      Current.set(organization: organization) { block.call }
    end
  end

  discard_on OrganizationUnavailable
end
