require "rails_helper"

RSpec.describe "Exportação", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user) }
  let(:sdr) { create(:user) }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
  end

  def export(resource, filters = {})
    perform_enqueued_jobs(only: DataExportJob) do
      post "/api/v1/data_exports", params: { resource: resource, filters: filters }, as: :json
    end
    expect(response).to have_http_status(:accepted)
    data["id"]
  end

  def csv_rows(body)
    expect(body.b).to start_with("\xEF\xBB\xBF".b)
    CSV.parse(body.dup.force_encoding("UTF-8").delete_prefix("﻿"), col_sep: ";")
  end

  it "gera CSV com filtros, compatível com Excel e sem injeção de fórmula, auditando pedido e download" do
    within_tenant(org) do
      create(:company, name: "=HYPERLINK(\"http://mal.example\")", document: "12345678000190")
      create(:company, name: "Outra")
    end
    sign_in_to(org, manager)

    id = export("companies", { q: "hyperlink" })
    get "/api/v1/data_exports/#{id}"
    expect(data).to include("status" => "completed", "row_count" => 1, "downloadable" => true)

    get "/api/v1/data_exports/#{id}/download"
    expect(response).to have_http_status(:ok)
    expect(response.headers["Content-Disposition"]).to include("attachment")
    rows = csv_rows(response.body)
    expect(rows.first.first(3)).to eq([ "Nome", "Razão social", "CNPJ" ])
    expect(rows.second.first).to eq("'=HYPERLINK(\"http://mal.example\")")

    actions = within_tenant(org) { AuditLog.where(auditable_id: id).pluck(:action) }
    expect(actions).to contain_exactly("data_export.requested", "data_export.downloaded")
  end

  it "exporta só os leads que a pessoa vê" do
    within_tenant(org) { create(:lead, owner: sdr) && create(:lead, owner: manager) }
    role = role_in(org, "sdr")
    role.update!(permissions: role.permissions + [ "data.export" ])
    sign_in_to(org, sdr)

    id = export("leads")
    get "/api/v1/data_exports/#{id}/download"
    expect(csv_rows(response.body).size).to eq(2) # cabeçalho + 1 lead
  end

  it "só quem pediu baixa; sem data.export não exporta; arquivo expirado não é entregue" do
    sign_in_to(org, manager)
    id = export("contacts")

    sign_in_to(org, owner)
    get "/api/v1/data_exports/#{id}/download"
    expect(response).to have_http_status(:not_found)

    sign_in_to(org, sdr)
    post "/api/v1/data_exports", params: { resource: "contacts" }, as: :json
    expect(response).to have_http_status(:forbidden)

    sign_in_to(org, manager)
    within_tenant(org) { DataExport.find(id).update!(expires_at: 1.minute.ago) }
    get "/api/v1/data_exports/#{id}/download"
    expect(response).to have_http_status(:gone)
  end

  it "apaga o arquivo quando expira" do
    sign_in_to(org, manager)
    id = export("companies")
    perform_enqueued_jobs(only: DataExportPurgeJob)
    expect(within_tenant(org) { DataExport.find(id).file.attached? }).to be(false)
  end
end
