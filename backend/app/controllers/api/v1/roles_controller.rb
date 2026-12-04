module Api
  module V1
    class RolesController < ApplicationController
      before_action :require_organization!

      def index
        authorize Role
        roles = policy_scope(Role).ordered
        counts = policy_scope(Membership).group(:role_id).count
        render_data(RoleSerializer.many(roles, members_count: counts))
      end

      def create
        authorize Role
        role = Roles::Save.call(actor: Current.membership, role: Role.new, attributes: role_params)
        render_data(RoleSerializer.one(role), status: :created)
      end

      def update
        role = find_role
        authorize role
        Roles::Save.call(actor: Current.membership, role: role, attributes: role_params)
        render_data(RoleSerializer.one(role))
      end

      def destroy
        role = find_role
        authorize role
        Roles::Destroy.call(role: role)
        head :no_content
      end

      private

      def find_role = policy_scope(Role).find(params[:id])

      def role_params = params.permit(:name, :description, permissions: [])
    end
  end
end
