module Api
  module V1
    class OrganizationsController < ApplicationController
      def index
        skip_authorization # lista apenas as organizações do próprio usuário
        organizations = Current.user.memberships_across_organizations.map(&:organization)
        ActiveRecord::Associations::Preloader.new(records: organizations, associations: :logo_attachment).call
        render_data(organizations.map { |organization| OrganizationSerializer.one(organization) })
      end

      def create
        authorize Organization
        organization = Organizations::Create.call(user: Current.user, attributes: organization_params)
        Current.session.update!(current_organization: organization)
        membership = Current.user.membership_in(organization.id)
        render_data(MeSerializer.one(Current.user, membership: membership), status: :created)
      end

      private

      def organization_params
        params.permit(:name, :document, :segment, :company_size, :timezone)
      end
    end
  end
end
