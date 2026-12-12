require "rails_helper"

RSpec.describe "Supressões (descadastros)", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user) }
  let(:sdr) { create(:user) }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
  end

  context "com privacy.manage" do
    before { sign_in_to(org, manager) }

    it "inclui à mão normalizando o endereço" do
      post "/api/v1/suppressions", params: { channel: "whatsapp", address: "(11) 98888-7777",
        notes: "Pediu por telefone" }, as: :json

      expect(response).to have_http_status(:created)
      expect(data).to include("channel" => "whatsapp", "address" => "+5511988887777", "reason" => "manual")
      expect(within_tenant(org) { AuditLog.where(action: "suppression.created").count }).to eq(1)
    end

    it "lista e busca" do
      within_tenant(org) do
        Privacy::Suppress.call(channel: "email", address: "ana@cliente.com.br", reason: "unsubscribed")
        Privacy::Suppress.call(channel: "email", address: "bia@cliente.com.br", reason: "bounced")
      end

      get "/api/v1/suppressions", params: { q: "bia" }

      expect(response).to have_http_status(:ok)
      expect(data.map { |row| row["address"] }).to eq([ "bia@cliente.com.br" ])
      expect(json.dig("meta", "pagination", "total")).to eq(1)
    end

    it "remove com motivo e registra na auditoria" do
      suppression = within_tenant(org) { Privacy::Suppress.call(channel: "email", address: "ana@cliente.com.br", reason: "manual") }

      delete "/api/v1/suppressions/#{suppression.id}", params: { reason: "Incluído por engano" }, as: :json

      expect(response).to have_http_status(:no_content)
      log = within_tenant(org) { AuditLog.find_by!(action: "suppression.removed") }
      expect(log.metadata).to include("reason" => "Incluído por engano", "address" => "ana@cliente.com.br")
    end

    it "não remove sem motivo", openapi: false do
      suppression = within_tenant(org) { Privacy::Suppress.call(channel: "email", address: "ana@cliente.com.br", reason: "manual") }
      delete "/api/v1/suppressions/#{suppression.id}"
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "não remove supressão anonimizada", openapi: false do
      suppression = within_tenant(org) do
        Suppression.create!(channel: "email", address: nil, reason: "erasure",
          address_digest: Privacy::AddressDigest.call(org.id, "email", "ana@x.com"))
      end

      delete "/api/v1/suppressions/#{suppression.id}", params: { reason: "x" }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json.dig("error", "code")).to eq("erasure_locked")
      expect(within_tenant(org) { Suppression.exists?(suppression.id) }).to be(true)
    end

    it "lista supressão anonimizada sem endereço", openapi: false do
      within_tenant(org) do
        Suppression.create!(channel: "email", address: nil, reason: "erasure",
          address_digest: Privacy::AddressDigest.call(org.id, "email", "ana@x.com"))
      end

      get "/api/v1/suppressions"

      expect(data.first).to include("address" => nil, "anonymized" => true)
    end

    it "não vê supressão de outra organização", openapi: false do
      foreign = within_tenant(create_organization) do
        Privacy::Suppress.call(channel: "email", address: "x@y.com", reason: "manual")
      end
      delete "/api/v1/suppressions/#{foreign.id}", params: { reason: "x" }, as: :json
      expect(response).to have_http_status(:not_found)
    end
  end

  it "SDR não acessa a lista", openapi: false do
    sign_in_to(org, sdr)
    get "/api/v1/suppressions"
    expect(response).to have_http_status(:forbidden)
  end
end
