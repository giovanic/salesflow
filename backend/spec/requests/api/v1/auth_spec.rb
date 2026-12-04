require "rails_helper"

RSpec.describe "Autenticação", type: :request do
  describe "POST /api/v1/auth/sign_up" do
    it "cria a conta, abre sessão e devolve o estado sem organização" do
      post "/api/v1/auth/sign_up", params: { name: "Ana", email: "Ana@Exemplo.com.br", password: "senha-segura-123" }, as: :json

      expect(response).to have_http_status(:created)
      expect(data.dig("user", "email")).to eq("ana@exemplo.com.br")
      expect(data["organizations"]).to eq([])
      expect(data["current_organization"]).to be_nil

      get "/api/v1/me"
      expect(response).to have_http_status(:ok)
    end

    it "valida senha curta e e-mail repetido" do
      create(:user, email: "ana@exemplo.com.br")
      post "/api/v1/auth/sign_up", params: { name: "Ana", email: "ana@exemplo.com.br", password: "curta" }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("validation_failed")
      expect(json.dig("error", "details").keys).to include("email", "password")
    end
  end

  describe "POST /api/v1/auth/sign_in" do
    let!(:user) { create(:user) }

    it "abre sessão com cookie httpOnly e já ativa a primeira organização" do
      org = create_organization(owner: user)
      post "/api/v1/auth/sign_in", params: { email: user.email, password: "senha-segura-123" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.headers["set-cookie"]).to match(/sf_session=.*httponly/i)
      expect(data.dig("current_organization", "id")).to eq(org.id)
      expect(data.dig("membership", "role", "key")).to eq("owner")
      expect(data.dig("membership", "permissions")).to match_array(Permissions::ALL)
    end

    it "recusa senha errada sem revelar se o e-mail existe" do
      post "/api/v1/auth/sign_in", params: { email: user.email, password: "errada-123456" }, as: :json
      expect(response).to have_http_status(:unauthorized)
      message_wrong_password = json.dig("error", "message")

      post "/api/v1/auth/sign_in", params: { email: "nao@existe.com", password: "errada-123456" }, as: :json
      expect(json.dig("error", "message")).to eq(message_wrong_password)
    end

    it "limita tentativas por IP" do
      10.times { post "/api/v1/auth/sign_in", params: { email: user.email, password: "x" * 12 }, as: :json }
      post "/api/v1/auth/sign_in", params: { email: user.email, password: "senha-segura-123" }, as: :json
      expect(response).to have_http_status(:too_many_requests)
      expect(error_code).to eq("rate_limited")
    end

    it "não aceita cookie forjado" do
      cookies["sf_session"] = SecureRandom.uuid
      get "/api/v1/me"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE /api/v1/auth/sign_out" do
    it "encerra a sessão no servidor" do
      user = create(:user)
      sign_in(user)
      expect { delete "/api/v1/auth/sign_out" }.to change(Session, :count).by(-1)
      get "/api/v1/me"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "redefinição de senha" do
    let!(:user) { create(:user) }

    it "responde 202 exista ou não o e-mail e só envia para quem existe" do
      post "/api/v1/auth/passwords", params: { email: "nao@existe.com" }, as: :json
      expect(response).to have_http_status(:accepted)
      expect(enqueued_jobs).to be_empty

      post "/api/v1/auth/passwords", params: { email: user.email }, as: :json
      expect(response).to have_http_status(:accepted)
      expect(PasswordResetDeliveryJob).to have_been_enqueued.with(user.id)
    end

    it "troca a senha com token válido e derruba as sessões abertas" do
      sign_in(user)
      token = user.password_reset_token

      put "/api/v1/auth/passwords/#{token}", params: { password: "nova-senha-456" }, as: :json
      expect(response).to have_http_status(:no_content)
      expect(user.sessions.count).to eq(0)
      expect(user.reload.authenticate("nova-senha-456")).to be_truthy

      put "/api/v1/auth/passwords/#{token}", params: { password: "outra-senha-789" }, as: :json
      expect(error_code).to eq("invalid_token")
    end

    it "recusa token inválido" do
      put "/api/v1/auth/passwords/inventado", params: { password: "nova-senha-456" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("invalid_token")
    end
  end
end
