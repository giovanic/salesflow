module Api
  module V1
    class MembershipsController < ApplicationController
      before_action :require_organization!

      def index
        authorize Membership
        scope = policy_scope(Membership).includes(:user, :role).joins(:user).order("users.name")
        scope = scope.where(status: params[:status]) if Membership::STATUSES.include?(params[:status])
        records, meta = paginate(scope)
        render_data(MembershipSerializer.many(records), meta: meta)
      end

      def update
        membership = find_membership
        authorize membership
        Members::Update.call(actor: Current.membership, membership: membership,
          role_id: params[:role_id], status: params[:status])
        render_data(MembershipSerializer.one(membership.reload))
      end

      def destroy
        membership = find_membership
        authorize membership
        Members::Remove.call(actor: Current.membership, membership: membership)
        head :no_content
      end

      private

      def find_membership = policy_scope(Membership).includes(:user, :role).find(params[:id])
    end
  end
end
