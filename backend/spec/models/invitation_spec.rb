require "rails_helper"

RSpec.describe Invitation do
  let!(:org) { create_organization }

  it "guarda só o resumo do token e encontra pelo token em claro" do
    invitation = within_tenant(org) { described_class.create!(email: "a@exemplo.com.br", role: Role.find_by!(key: "sdr")) }
    expect(invitation.token).to be_present
    expect(invitation.token_digest).not_to eq(invitation.token)
    expect(described_class.find_by_token(invitation.token)).to eq(invitation)
    expect(described_class.find_by_token("outro")).to be_nil
  end

  it "calcula status" do
    invitation = within_tenant(org) { described_class.create!(email: "a@exemplo.com.br", role: Role.find_by!(key: "sdr")) }
    expect(invitation.status).to eq("pending")
    invitation.expires_at = 1.second.ago
    expect(invitation.status).to eq("expired")
    invitation.revoked_at = Time.current
    expect(invitation.status).to eq("revoked")
  end
end
