module Api
  module V1
    # Link público do convite: consulta (sem login) e aceite (com login do e-mail convidado).
    class InvitationTokensController < ApplicationController
      allow_unauthenticated_access only: :show
      skip_after_action :verify_authorized
      # O token é longo e aleatório: o limite só segura varredura, sem barrar um time na mesma rede.
      rate_limit to: 300, within: 10.minutes, with: -> { render_rate_limited }

      def show
        invitation = Invitation.find_by_token(params[:token])
        raise ApplicationError::InvalidToken, "Convite inválido ou expirado" unless invitation&.pending?

        render_data({
          email: invitation.email,
          organization: { name: invitation.organization.name },
          role: { name: invitation.role.name },
          expires_at: invitation.expires_at.iso8601,
          account_exists: User.exists?(email: invitation.email)
        })
      end

      def accept
        membership = Members::AcceptInvitation.call(user: Current.user, token: params[:token])
        Current.session.update!(current_organization_id: membership.organization_id)
        render_data(MeSerializer.one(Current.user, membership: Current.user.membership_in(membership.organization_id)))
      end
    end
  end
end
