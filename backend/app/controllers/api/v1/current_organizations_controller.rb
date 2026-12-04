module Api
  module V1
    # Organização ativa da sessão (recurso singular).
    class CurrentOrganizationsController < ApplicationController
      before_action :require_organization!

      def show
        authorize Current.organization
        render_data(OrganizationSerializer.one(Current.organization))
      end

      def update
        organization = Current.organization
        authorize organization
        organization.assign_attributes(params.permit(:name, :document, :segment, :company_size, :timezone))
        organization.onboarding_completed_at ||= Time.current if params[:onboarding_completed] == true
        changes = organization.changes.except("updated_at")
        organization.save!
        AuditLog.record!("organization.updated", auditable: organization, changeset: changes) if changes.any?
        render_data(OrganizationSerializer.one(organization))
      end
    end
  end
end
