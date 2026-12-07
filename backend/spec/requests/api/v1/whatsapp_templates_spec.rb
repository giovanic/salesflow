require "rails_helper"

RSpec.describe "Modelos do WhatsApp", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user) }
  let(:executive) { create(:user) }
  let!(:account) { within_tenant(org) { create(:channel_account, :whatsapp_sandbox, default: true) } }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: executive, role: "account_executive")
  end

  it "o administrador sincroniza os modelos da conta" do
    sign_in_to(org, owner)
    post "/api/v1/channel_accounts/#{account.id}/sync_templates"

    expect(response).to have_http_status(:ok)
    expect(data["settings"]["templates_count"]).to eq(2)
    expect(within_tenant(org) { account.reload.settings["templates"].map { |t| t["name"] } })
      .to eq(%w[primeiro_contato retomar_contato])
  end

  it "quem monta cadências lê os modelos da conta padrão" do
    within_tenant(org) { Channels::SyncTemplates.call(account: account) }
    sign_in_to(org, manager)

    get "/api/v1/whatsapp_templates"

    expect(response).to have_http_status(:ok)
    expect(data.first).to include("name" => "primeiro_contato", "language" => "pt_BR", "params_count" => 2)
  end

  it "sem conta de WhatsApp devolve lista vazia", openapi: false do
    within_tenant(org) { account.destroy! }
    sign_in_to(org, manager)
    get "/api/v1/whatsapp_templates"
    expect(data).to eq([])
  end

  it "quem só lê conversas não vê os modelos", openapi: false do
    sign_in_to(org, executive)
    get "/api/v1/whatsapp_templates"
    expect(response).to have_http_status(:forbidden)
  end
end
