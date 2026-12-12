module Plans
  # Troca o plano, com registro na auditoria da organização. Só o time do SalesFlow usa (lib/tasks/plans.rake).
  class Change < ApplicationService
    def initialize(organization:, plan:)
      @organization = organization
      @plan = Plan.fetch(plan)
    end

    def call
      before = @organization.plan
      return @organization if before == @plan.key

      transaction do
        @organization.update!(plan: @plan.key)
        AuditLog.record!("organization.plan_changed", auditable: @organization, organization: @organization,
          changeset: { plan: [ before, @plan.key ] })
      end
      @organization
    end
  end
end
