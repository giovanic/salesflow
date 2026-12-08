require "rails_helper"

RSpec.describe "Integrações (contas de canal)", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:admin) { create(:user) }
  let(:sdr) { create(:user, name: "Sofia SDR") }

  before do
    add_member(org, user: admin, role: "admin")
    add_member(org, user: sdr, role: "sdr")
  end

  let(:smtp_params) do
    { channel: "email", provider: "smtp_imap", name: "Caixa da Sofia", user_id: sdr.id, daily_limit: 150,
      settings: { from_address: "sofia@empresa.com.br", from_name: "Sofia", smtp_host: "smtp.empresa.com.br",
                  smtp_port: 587, smtp_username: "sofia@empresa.com.br", imap_host: "imap.empresa.com.br",
                  imap_port: 993, imap_username: "sofia@empresa.com.br" },
      smtp_password: "senha-smtp", imap_password: "senha-imap" }
  end

  context "como administrador" do
    before { sign_in_to(org, admin) }

    it "conecta uma caixa de e-mail sem devolver as senhas" do
      post "/api/v1/channel_accounts", params: smtp_params, as: :json

      expect(response).to have_http_status(:created)
      expect(response.body).not_to include("senha-smtp")
      expect(data).to include("provider" => "smtp_imap", "has_credentials" => true, "daily_limit" => 150)
      expect(data["user"]).to include("id" => sdr.id)
      expect(data["settings"]).to include("smtp_host" => "smtp.empresa.com.br")
      log = within_tenant(org) { AuditLog.find_by!(action: "channel_account.created") }
      expect(log.changeset.to_json).not_to include("senha")
    end

    it "lista as contas" do
      within_tenant(org) { create(:channel_account, default: true) }
      get "/api/v1/channel_accounts"
      expect(response).to have_http_status(:ok)
      expect(data.size).to eq(1)
    end

    it "edita sem mandar a senha e mantém a anterior" do
      post "/api/v1/channel_accounts", params: smtp_params, as: :json
      id = data["id"]

      patch "/api/v1/channel_accounts/#{id}", params: { name: "Caixa nova", smtp_password: "" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(data["name"]).to eq("Caixa nova")
      account = within_tenant(org) { ChannelAccount.find(id) }
      expect(account.credentials).to include("smtp_password" => "senha-smtp", "imap_password" => "senha-imap")
    end

    it "mostra a URL do webhook e o token de verificação do WhatsApp" do
      post "/api/v1/channel_accounts", params: { channel: "whatsapp", provider: "whatsapp_cloud", name: "WhatsApp",
        settings: { phone_number_id: "123", waba_id: "456" }, access_token: "tok", app_secret: "seg" }, as: :json

      expect(response).to have_http_status(:created)
      expect(data["webhook_url"]).to match(%r{/webhooks/whatsapp/[\w-]+\z})
      expect(data["verify_token"]).to be_present
      expect(response.body).not_to include("\"tok\"")
    end

    it "testa a conexão e marca erro quando o provedor recusa a credencial" do
      account = within_tenant(org) { create(:channel_account, :smtp_imap, status: "active") }
      allow_any_instance_of(Channels::SmtpImap).to receive(:test_connection)
        .and_raise(Channels::Errors::AuthFailed, "535 autenticação recusada")

      post "/api/v1/channel_accounts/#{account.id}/test"

      expect(response).to have_http_status(:ok)
      expect(data).to include("status" => "error", "status_message" => "535 autenticação recusada")
      expect(data["last_checked_at"]).to be_present
    end

    it "testa a conexão com sucesso e reativa a conta" do
      account = within_tenant(org) { create(:channel_account, status: "error", status_message: "falhou") }

      post "/api/v1/channel_accounts/#{account.id}/test"

      expect(data).to include("status" => "active", "status_message" => nil)
    end

    it "exclui uma conta" do
      account = within_tenant(org) { create(:channel_account) }
      delete "/api/v1/channel_accounts/#{account.id}"
      expect(response).to have_http_status(:no_content)
      expect(within_tenant(org) { ChannelAccount.exists?(account.id) }).to be(false)
    end

    it "não vê conta de outra organização", openapi: false do
      other_org = create_organization
      foreign = within_tenant(other_org) { create(:channel_account) }
      get "/api/v1/channel_accounts/#{foreign.id}"
      expect(response).to have_http_status(:not_found)
    end

    it "recusa provedor que não serve ao canal", openapi: false do
      post "/api/v1/channel_accounts", params: smtp_params.merge(channel: "whatsapp"), as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  context "como SDR (sem integrations.manage)" do
    before { sign_in_to(org, sdr) }

    it "não lista nem cria", openapi: false do
      get "/api/v1/channel_accounts"
      expect(response).to have_http_status(:forbidden)
      post "/api/v1/channel_accounts", params: smtp_params, as: :json
      expect(response).to have_http_status(:forbidden)
    end
  end
end
