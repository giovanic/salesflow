module Api
  module V1
    class InvitationsController < ApplicationController
      before_action :require_organization!

      def index
        authorize Invitation
        scope = policy_scope(Invitation).pending.includes(:role, :invited_by).order(created_at: :desc)
        records, meta = paginate(scope)
        render_data(InvitationSerializer.many(records), meta: meta)
      end

      def create
        authorize Invitation
        invitation = Members::Invite.call(actor: Current.membership,
          email: params.require(:email), role_id: params.require(:role_id))
        render_data(InvitationSerializer.one(invitation), status: :created)
      end

      def resend
        invitation = find_invitation
        authorize invitation
        raise ApplicationError::Conflict, "Convite já aceito ou revogado" if invitation.accepted_at || invitation.revoked_at
        # Reenviar um vencido volta a ocupar uma vaga do plano.
        Invitation.transaction { Plans::Limits.current.check!(:members) } unless invitation.pending?

        InvitationDeliveryJob.perform_later(invitation.organization_id, invitation.id)
        AuditLog.record!("invitation.resent", auditable: invitation)
        head :accepted
      end

      def destroy
        invitation = find_invitation
        authorize invitation
        raise ApplicationError::Conflict, "Convite já aceito" if invitation.accepted_at

        invitation.update!(revoked_at: Time.current) unless invitation.revoked_at
        AuditLog.record!("invitation.revoked", auditable: invitation)
        head :no_content
      end

      private

      def find_invitation = policy_scope(Invitation).find(params[:id])
    end
  end
end
