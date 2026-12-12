module Privacy
  # Aplica as regras de retenção de uma organização e registra as contagens na auditoria.
  class RetentionJob < TenantJob
    queue_as :low

    def perform(_organization_id)
      organization = ActsAsTenant.current_tenant
      counts = Retention::Rules.new(organization).run
      AuditLog.record!("privacy.retention_run", auditable: organization, metadata: counts.stringify_keys)
    end
  end
end
