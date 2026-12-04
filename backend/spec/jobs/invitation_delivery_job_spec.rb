require "rails_helper"

RSpec.describe InvitationDeliveryJob do
  let(:owner) { create(:user, name: "Dona") }
  let!(:org) { create_organization(owner: owner, name: "Acme") }
  let!(:invitation) do
    within_tenant(org) { Invitation.create!(email: "nova@exemplo.com.br", role: Role.find_by!(key: "sdr"), invited_by: owner) }
  end

  it "envia e-mail com link cujo token corresponde ao resumo salvo" do
    described_class.perform_now(org.id, invitation.id)

    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq([ "nova@exemplo.com.br" ])
    expect(mail.subject).to include("Acme")
    token = mail.text_part.body.to_s[%r{/convite/([\w-]+)}, 1]
    expect(Invitation.find_by_token(token)).to eq(invitation)
  end

  it "não envia convite revogado" do
    within_tenant(org) { invitation.update!(revoked_at: Time.current) }
    described_class.perform_now(org.id, invitation.id)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "não encontra convite quando chamado com a organização errada" do
    other = create_organization
    expect { described_class.perform_now(other.id, invitation.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
