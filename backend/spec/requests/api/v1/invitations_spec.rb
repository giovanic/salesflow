require "rails_helper"

RSpec.describe "Convites", type: :request do
  let(:owner) { create(:user, name: "Dona") }
  let!(:org) { create_organization(owner: owner, name: "Acme") }
  let(:sdr_role) { role_in(org, "sdr") }

  def invite(email)
    post "/api/v1/invitations", params: { email: email, role_id: sdr_role.id }, as: :json
  end

  # Executa o job de envio e devolve o token presente no link do e-mail.
  def deliver_and_extract_token
    perform_enqueued_jobs(only: InvitationDeliveryJob)
    body = ActionMailer::Base.deliveries.last.text_part.body.to_s
    body[%r{/convite/([\w-]+)}, 1]
  end

  context "como proprietário" do
    before { sign_in_to(org, owner) }

    it "cria o convite, enfileira o envio e o lista como pendente" do
      invite("Nova@Exemplo.com.br")
      expect(response).to have_http_status(:created)
      expect(data).to include("email" => "nova@exemplo.com.br", "status" => "pending")
      expect(InvitationDeliveryJob).to have_been_enqueued.with(org.id, data["id"])

      get "/api/v1/invitations"
      expect(data.size).to eq(1)
    end

    it "recusa convite duplicado pendente e convite para quem já é membro" do
      invite("nova@exemplo.com.br")
      invite("nova@exemplo.com.br")
      expect(response).to have_http_status(:conflict)

      invite(owner.email)
      expect(response).to have_http_status(:conflict)
    end

    it "permite convidar de novo quando o anterior expirou" do
      invite("nova@exemplo.com.br")
      within_tenant(org) { Invitation.last.update!(expires_at: 1.minute.ago) }
      invite("nova@exemplo.com.br")
      expect(response).to have_http_status(:created)
    end

    it "revoga o convite e o link deixa de valer" do
      invite("nova@exemplo.com.br")
      id = data["id"]
      token = deliver_and_extract_token

      delete "/api/v1/invitations/#{id}"
      expect(response).to have_http_status(:no_content)
      get "/api/v1/invitation_tokens/#{token}"
      expect(error_code).to eq("invalid_token")
    end

    it "reenviar gera link novo e invalida o anterior" do
      invite("nova@exemplo.com.br")
      id = data["id"]
      first_token = deliver_and_extract_token

      post "/api/v1/invitations/#{id}/resend"
      expect(response).to have_http_status(:accepted)
      second_token = deliver_and_extract_token

      expect(second_token).not_to eq(first_token)
      get "/api/v1/invitation_tokens/#{first_token}"
      expect(error_code).to eq("invalid_token")
      get "/api/v1/invitation_tokens/#{second_token}"
      expect(response).to have_http_status(:ok)
    end
  end

  describe "aceite pelo link" do
    let!(:token) do
      sign_in_to(org, owner)
      invite("nova@exemplo.com.br")
      deliver_and_extract_token.tap { delete "/api/v1/auth/sign_out" }
    end

    it "mostra os dados públicos do convite sem login" do
      get "/api/v1/invitation_tokens/#{token}"
      expect(response).to have_http_status(:ok)
      expect(data).to include("email" => "nova@exemplo.com.br", "account_exists" => false)
      expect(data.dig("organization", "name")).to eq("Acme")
    end

    it "nova conta com o e-mail convidado aceita e entra na organização com a função do convite" do
      post "/api/v1/auth/sign_up", params: { name: "Nova", email: "nova@exemplo.com.br", password: "senha-segura-123" }, as: :json
      post "/api/v1/invitation_tokens/#{token}/accept"

      expect(response).to have_http_status(:ok)
      expect(data.dig("current_organization", "id")).to eq(org.id)
      expect(data.dig("membership", "role", "key")).to eq("sdr")

      post "/api/v1/invitation_tokens/#{token}/accept"
      expect(error_code).to eq("invalid_token")
    end

    it "conta com outro e-mail não aceita" do
      intruder = create(:user)
      sign_in(intruder)
      post "/api/v1/invitation_tokens/#{token}/accept"
      expect(response).to have_http_status(:forbidden)
      expect(within_tenant(org) { Membership.exists?(user: intruder) }).to be(false)
    end

    it "aceite exige login" do
      post "/api/v1/invitation_tokens/#{token}/accept"
      expect(response).to have_http_status(:unauthorized)
    end

    it "convite expirado não é aceito" do
      within_tenant(org) { Invitation.last.update!(expires_at: 1.minute.ago) }
      post "/api/v1/auth/sign_up", params: { name: "Nova", email: "nova@exemplo.com.br", password: "senha-segura-123" }, as: :json
      post "/api/v1/invitation_tokens/#{token}/accept"
      expect(error_code).to eq("invalid_token")
    end
  end
end
