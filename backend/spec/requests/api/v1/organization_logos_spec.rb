require "rails_helper"

RSpec.describe "Logo da organização", type: :request do
  let(:user) { create(:user) }
  let!(:org) { create_organization(owner: user) }

  before { sign_in(user) }

  def upload(data, filename: "logo.png")
    file = Rack::Test::UploadedFile.new(StringIO.new(data), "image/png", true, original_filename: filename)
    post "/api/v1/organization/logo", params: { file: file }
  end

  it "envia, mostra, troca e remove o logo, com registro na auditoria" do
    get "/api/v1/organization/logo"
    expect(response).to have_http_status(:not_found)

    upload(png)
    expect(response).to have_http_status(:ok)
    first = data["logo_version"]
    expect(first).to be_present
    get "/api/v1/organization/logo"
    expect(response.media_type).to eq("image/png")
    expect(response.body.b).to eq(png)

    upload(png(width: 300))
    expect(data["logo_version"]).not_to eq(first)

    delete "/api/v1/organization/logo"
    expect(data["logo_version"]).to be_nil
    expect(org.reload.logo).not_to be_attached
    expect(AuditLog.where(organization: org, action: "organization.logo_changed").order(:created_at).pluck(:metadata))
      .to eq([ { "removed" => false }, { "removed" => false }, { "removed" => true } ])
  end

  it "recusa o que não é PNG, mesmo com o nome e o tipo de PNG, e imagem grande demais" do
    { "<svg onload='alert(1)'/>" => "Envie o logo em PNG", "" => "Envie o logo em PNG",
      png(width: 5000) => "O logo pode ter até 640 × 320 pixels",
      png + ("\0" * 200.kilobytes) => "O logo pode ter até 200 KB" }.each do |content, message|
      upload(content)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json.dig("error", "message")).to eq(message)
    end
    expect(org.reload.logo).not_to be_attached
  end

  it "só quem configura a organização troca o logo, e cada organização vê o próprio" do
    upload(png)
    reader = create(:user)
    add_member(org, user: reader, role: "viewer")
    sign_in_to(org, reader)

    get "/api/v1/organization/logo"
    expect(response).to have_http_status(:ok)
    upload(png)
    expect(response).to have_http_status(:forbidden)
    delete "/api/v1/organization/logo"
    expect(response).to have_http_status(:forbidden)

    outsider = create(:user)
    create_organization(owner: outsider)
    sign_in(outsider)
    get "/api/v1/organization/logo"
    expect(response).to have_http_status(:not_found)
  end
end
