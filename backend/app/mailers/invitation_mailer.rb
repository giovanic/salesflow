class InvitationMailer < ApplicationMailer
  def invite(invitation, token)
    @invitation = invitation
    @organization = invitation.organization
    @inviter = invitation.invited_by&.name || "Uma pessoa da equipe"
    @expires_on = I18n.l(invitation.expires_at.in_time_zone(@organization.timezone).to_date, format: :long)
    @url = app_url("/convite/#{token}")
    mail to: invitation.email, subject: "Convite para #{@organization.name} no SalesFlow"
  end
end
