class InvitationMailer < ApplicationMailer
  def invite(invitation, token)
    @invitation = invitation
    @organization = invitation.organization
    @inviter = invitation.invited_by
    @url = app_url("/convite/#{token}")
    mail to: invitation.email, subject: "Convite para #{@organization.name} no SalesFlow"
  end
end
