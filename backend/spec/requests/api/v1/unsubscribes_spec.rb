require "rails_helper"

RSpec.describe "Descadastro público", type: :request do
  let!(:org) { create_organization(name: "Acme Vendas") }
  let(:contact) { within_tenant(org) { create(:contact, email: "ana.souza@cliente.com.br") } }
  let(:token) { within_tenant(org) { Privacy::UnsubscribeToken.generate_for_contact(contact, "email") } }

  it "mostra para quem é o descadastro sem expor o endereço inteiro" do
    get "/api/v1/unsubscribe/#{token}"

    expect(response).to have_http_status(:ok)
    expect(data).to include("organization_name" => "Acme Vendas", "channel" => "email", "already" => false)
    expect(data["masked_address"]).to eq("an***@cliente.com.br")
  end

  it "descadastra sem login e é idempotente" do
    2.times { post "/api/v1/unsubscribe/#{token}" }

    expect(response).to have_http_status(:ok)
    within_tenant(org) do
      expect(Suppression.where(channel: "email", address: "ana.souza@cliente.com.br").count).to eq(1)
      expect(Suppression.last.reason).to eq("unsubscribed")
      expect(contact.consents.find_by(channel: "email").status).to eq("opted_out")
    end
    get "/api/v1/unsubscribe/#{token}"
    expect(data["already"]).to be(true)
  end

  it "aceita o POST de um clique (RFC 8058) com corpo de formulário", openapi: false do
    post "/api/v1/unsubscribe/#{token}", params: "List-Unsubscribe=One-Click",
      headers: { "CONTENT_TYPE" => "application/x-www-form-urlencoded" }
    expect(response).to have_http_status(:ok)
    expect(within_tenant(org) { Suppression.count }).to eq(1)
  end

  it "recusa token adulterado", openapi: false do
    post "/api/v1/unsubscribe/#{token}x"
    expect(response).to have_http_status(:not_found)
    get "/api/v1/unsubscribe/qualquer-coisa"
    expect(response).to have_http_status(:not_found)
  end
end
