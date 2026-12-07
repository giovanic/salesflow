require "rails_helper"

RSpec.describe ChannelAccount do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }

  before { add_member(org, user: sdr) }

  it "tem uma conta padrão por canal: marcar outra desmarca a anterior" do
    within_tenant(org) do
      first = create(:channel_account, default: true)
      second = create(:channel_account, default: true)
      whatsapp = create(:channel_account, :whatsapp_sandbox, default: true)

      expect(first.reload.default).to be(false)
      expect(second.reload.default).to be(true)
      expect(whatsapp.reload.default).to be(true)
    end
  end

  it "aceita uma caixa por pessoa em cada canal" do
    within_tenant(org) do
      create(:channel_account, user: sdr)
      other = build(:channel_account, user: sdr)
      expect(other).not_to be_valid
      expect(other.errors[:user_id]).to be_present
      expect(build(:channel_account, :whatsapp_sandbox, user: sdr)).to be_valid
    end
  end

  it "só aceita como dona da caixa uma pessoa ativa da organização" do
    outsider = create(:user)
    within_tenant(org) do
      account = build(:channel_account, user: outsider)
      expect(account).not_to be_valid
      expect(account.errors[:user]).to be_present
    end
  end

  it "guarda as credenciais criptografadas" do
    within_tenant(org) do
      account = create(:channel_account, :smtp_imap)
      raw = described_class.connection.select_value("SELECT credentials FROM channel_accounts WHERE id = '#{account.id}'")
      expect(raw).not_to include("senha-smtp")
      expect(account.reload.credentials).to include("smtp_password" => "senha-smtp")
    end
  end

  it "gera token de webhook e de verificação" do
    within_tenant(org) do
      account = create(:channel_account, :whatsapp)
      expect(account.webhook_token).to be_present
      expect(account.verify_token).to be_present
    end
  end

  describe ".sender_for" do
    it "usa a caixa ativa da pessoa e, sem ela, a padrão da organização" do
      within_tenant(org) do
        default = create(:channel_account, default: true)
        expect(described_class.sender_for(channel: "email", user: sdr)).to eq(default)

        personal = create(:channel_account, user: sdr)
        expect(described_class.sender_for(channel: "email", user: sdr)).to eq(personal)

        personal.update!(status: "error")
        expect(described_class.sender_for(channel: "email", user: sdr)).to eq(default)

        default.update!(status: "disabled")
        expect(described_class.sender_for(channel: "email", user: sdr)).to be_nil
      end
    end
  end
end
