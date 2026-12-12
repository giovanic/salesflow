require "rails_helper"

RSpec.describe InvitationMailer do
  let(:organization) { create_organization(name: "Alfa <b>& Filhos</b>") }

  def invite
    within_tenant(organization) do
      invitation = Invitation.create!(email: "nova@x.com", role: role_in(organization, "sdr"), expires_at: Time.utc(2026, 12, 20, 1))
      described_class.invite(invitation, "token-do-convite").message
    end
  end

  it "leva o logo dentro do e-mail, o link no botão e a validade no fuso da organização" do
    mail = invite
    html = mail.html_part.decoded
    expect(html).to include("cid:#{mail.attachments['logo.png'].cid}", %(href="http), "/convite/token-do-convite", "Aceitar convite")
    expect(html).to include("19 de dezembro de 2026") # 20/12 à 1h UTC ainda é dia 19 em São Paulo
    expect(mail.text_part.decoded).to include("/convite/token-do-convite", "19 de dezembro de 2026")
  end

  it "não interpreta HTML no nome da organização" do
    expect(invite.html_part.decoded).to include("Alfa &lt;b&gt;&amp; Filhos&lt;/b&gt;").and(satisfy { |html| html.exclude?("<b>&") })
  end
end
