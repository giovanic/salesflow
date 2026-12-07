require "rails_helper"

# Teste crítico 1 aplicado ao CRM: a organização A não lê nem altera nada da B, por nenhuma rota.
RSpec.describe "Isolamento do CRM entre organizações", type: :request, openapi: false do
  let(:alice) { create(:user) }
  let(:bob) { create(:user) }
  let!(:org_a) { create_organization(owner: alice, name: "Org A") }
  let!(:org_b) { create_organization(owner: bob, name: "Org B") }
  let!(:records_b) do
    within_tenant(org_b) do
      company = create(:company, name: "Segredo B", document: "11222333000181")
      contact = create(:contact, company: company, email: "segredo@b.com.br")
      lead = create(:lead, contact: contact, owner: bob)
      lead.replace_tags!([ "Tag B" ])
      activity = create(:activity, lead: lead, user: bob, subject: "Ligação B")
      import = DataImport.create!(kind: "companies", filename: "b.csv", user: bob)
      export = DataExport.create!(resource: "leads", user: bob)
      create(:team, name: "Equipe B")
      create(:meeting, lead: lead, booked_by: bob, assigned_to: bob)
      { company: company, contact: contact, lead: lead, activity: activity, tag: Tag.sole,
        stage: PipelineStage.entry, import: import, export: export }
    end
  end

  before { sign_in_to(org_a, alice) }

  it "listagens trazem só dados da própria organização" do
    %w[companies contacts leads tags data_imports data_exports teams meetings].each do |resource|
      get "/api/v1/#{resource}"
      expect(response).to have_http_status(:ok), resource
      expect(data).to eq([]), resource
    end

    get "/api/v1/pipeline_stages"
    expect(data.map { _1["id"] }).not_to include(records_b[:stage].id)
    expect(data.sum { _1["leads_count"].to_i }).to eq(0)

    get "/api/v1/companies", params: { q: "Segredo" }
    expect(data).to eq([])
  end

  it "ler, alterar ou excluir por id da outra organização dá 404" do
    company, contact, lead = records_b.values_at(:company, :contact, :lead)
    requests = [
      [ :get, "/api/v1/companies/#{company.id}" ], [ :patch, "/api/v1/companies/#{company.id}" ],
      [ :delete, "/api/v1/companies/#{company.id}" ], [ :get, "/api/v1/companies/#{company.id}/history" ],
      [ :get, "/api/v1/contacts/#{contact.id}" ], [ :delete, "/api/v1/contacts/#{contact.id}" ],
      [ :get, "/api/v1/leads/#{lead.id}" ], [ :patch, "/api/v1/leads/#{lead.id}" ],
      [ :get, "/api/v1/leads/#{lead.id}/history" ], [ :get, "/api/v1/activities?lead_id=#{lead.id}" ],
      [ :patch, "/api/v1/activities/#{records_b[:activity].id}" ],
      [ :delete, "/api/v1/activities/#{records_b[:activity].id}" ],
      [ :patch, "/api/v1/tags/#{records_b[:tag].id}" ], [ :delete, "/api/v1/pipeline_stages/#{records_b[:stage].id}" ],
      [ :get, "/api/v1/data_imports/#{records_b[:import].id}" ],
      [ :post, "/api/v1/data_imports/#{records_b[:import].id}/start" ],
      [ :get, "/api/v1/data_exports/#{records_b[:export].id}/download" ]
    ]
    requests.each do |method, path|
      public_send(method, path, params: { name: "Invadido", notes: "x" }, as: :json)
      expect(response).to have_http_status(:not_found), "#{method.upcase} #{path} → #{response.status}"
    end
    expect(within_tenant(org_b) { company.reload.name }).to eq("Segredo B")
  end

  it "não deixa referenciar registros da outra organização ao criar" do
    post "/api/v1/contacts", params: { name: "X", legal_basis: "consent", company_id: records_b[:company].id }, as: :json
    expect(response).to have_http_status(:not_found)

    post "/api/v1/leads", params: { company_id: records_b[:company].id }, as: :json
    expect(response).to have_http_status(:not_found)

    company_a = within_tenant(org_a) { create(:company) }
    post "/api/v1/leads", params: { company_id: company_a.id, pipeline_stage_id: records_b[:stage].id }, as: :json
    expect(response).to have_http_status(:not_found)

    post "/api/v1/activities", params: { lead_id: records_b[:lead].id, kind: "note", subject: "x" }, as: :json
    expect(response).to have_http_status(:not_found)

    post "/api/v1/data_exports", params: { resource: "leads", filters: { company_id: records_b[:company].id } }, as: :json
    perform_enqueued_jobs(only: DataExportJob)
    expect(within_tenant(org_a) { DataExport.sole.row_count }).to eq(0)
  end

  it "o banco recusa lead, contato, atividade ou tag apontando para outra organização (FKs compostas)" do
    now = Time.current
    company_b, contact_b, lead_b, tag_b, stage_b = records_b.values_at(:company, :contact, :lead, :tag, :stage)
    stage_a = within_tenant(org_a) { PipelineStage.entry }
    inserts = [
      -> { Contact.insert!({ organization_id: org_a.id, company_id: company_b.id, name: "x", legal_basis: "consent", created_at: now, updated_at: now }) },
      -> { Lead.insert!({ organization_id: org_a.id, contact_id: contact_b.id, pipeline_stage_id: stage_a.id, stage_changed_at: now, created_at: now, updated_at: now }) },
      -> { Lead.insert!({ organization_id: org_a.id, company_id: company_b.id, pipeline_stage_id: stage_b.id, stage_changed_at: now, created_at: now, updated_at: now }) },
      -> { Activity.insert!({ organization_id: org_a.id, lead_id: lead_b.id, kind: "note", subject: "x", occurred_at: now, created_at: now, updated_at: now }) },
      -> { Tagging.insert!({ organization_id: org_a.id, tag_id: tag_b.id, taggable_type: "Company", taggable_id: company_b.id, created_at: now }) }
    ]
    inserts.each do |insert|
      expect { ActsAsTenant.without_tenant { ActiveRecord::Base.transaction(requires_new: true) { insert.call } } }
        .to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end

  it "modelos do CRM falham sem organização definida" do
    [ Company, Contact, Lead, Activity, Tag, PipelineStage, HistoryEvent, DataImport, DataExport ].each do |model|
      expect { model.count }.to raise_error(ActsAsTenant::Errors::NoTenantSet), model.name
    end
  end
end
