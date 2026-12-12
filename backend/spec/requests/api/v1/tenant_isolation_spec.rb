require "rails_helper"

# Teste crítico 1: a organização A não acessa dados da B — por nenhuma rota.
RSpec.describe "Isolamento entre organizações", type: :request, openapi: false do
  let(:alice) { create(:user, name: "Alice") }
  let(:bob) { create(:user, name: "Bob") }
  let!(:org_a) { create_organization(owner: alice, name: "Org A") }
  let!(:org_b) { create_organization(owner: bob, name: "Org B") }
  let!(:member_b) { add_member(org_b, role: "sdr") }
  let!(:invitation_b) do
    within_tenant(org_b) do
      Invitation.create!(email: "convidado-b@exemplo.com.br", role: Role.find_by!(key: "viewer"), invited_by: bob)
    end
  end

  before { sign_in_to(org_a, alice) }

  it "não permite ativar organização da qual não é membro" do
    switch_to(org_b)
    expect(response).to have_http_status(:not_found)
    get "/api/v1/organization"
    expect(data["id"]).to eq(org_a.id)
  end

  it "lista apenas membros, convites, funções e auditoria da própria organização" do
    get "/api/v1/memberships"
    expect(data.map { _1.dig("user", "email") }).to eq([ alice.email ])

    get "/api/v1/invitations"
    expect(data).to be_empty

    get "/api/v1/roles"
    role_ids = data.map { _1["id"] }
    expect(role_ids).to match_array(within_tenant(org_a) { Role.pluck(:id) })

    get "/api/v1/audit_logs"
    expect(data.map { _1["auditable_id"] }).not_to include(org_b.id, invitation_b.id)
  end

  it "devolve 404 ao tentar alterar ou remover recursos da outra organização por id" do
    patch "/api/v1/memberships/#{member_b.id}", params: { status: "suspended" }, as: :json
    expect(response).to have_http_status(:not_found)

    delete "/api/v1/memberships/#{member_b.id}"
    expect(response).to have_http_status(:not_found)

    delete "/api/v1/invitations/#{invitation_b.id}"
    expect(response).to have_http_status(:not_found)

    role_b = role_in(org_b, "sdr")
    patch "/api/v1/roles/#{role_b.id}", params: { name: "Invadido" }, as: :json
    expect(response).to have_http_status(:not_found)

    expect(member_b.reload).to be_active
    expect(invitation_b.reload.revoked_at).to be_nil
    expect(role_b.reload.name).to eq("SDR / BDR")
  end

  it "não deixa atribuir a um membro uma função de outra organização" do
    member_a = add_member(org_a, role: "viewer")
    patch "/api/v1/memberships/#{member_a.id}", params: { role_id: role_in(org_b, "admin").id }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(within_tenant(org_a) { member_a.reload.role.key }).to eq("viewer")
  end

  it "não deixa convidar com função de outra organização" do
    post "/api/v1/invitations", params: { email: "x@exemplo.com.br", role_id: role_in(org_b, "viewer").id }, as: :json
    expect(response).to have_http_status(:not_found)
  end

  context "AI Copilot" do
    include CadenceHelpers

    let(:lead_b) { within_tenant(org_b) { create(:lead, owner: bob) } }
    let(:records_b) do
      within_tenant(org_b) do
        conversation = Conversation.create!(lead: lead_b, contact: lead_b.contact, channel: "email", subject: "Oi")
        meeting = create(:meeting, lead: lead_b, booked_by: bob, assigned_to: bob)
        { lead_id: lead_b.id, conversation_id: conversation.id, meeting_id: meeting.id }
      end.merge(cadence_id: build_cadence(org_b, steps: [ email_step ]).id)
    end
    let!(:request_b) { within_tenant(org_b) { create(:ai_request, user: bob, cost_micros: 90_000) } }

    before do
      enable_ai(org_a)
      enable_ai(org_b, monthly_credit_limit: 77)
    end

    it "lead, conversa, reunião, cadência e pedido de outra organização são 404" do
      features = { lead_id: "lead_summary", conversation_id: "conversation_analysis", meeting_id: "meeting_prep",
                   cadence_id: "cadence_step_draft" }
      records_b.each do |column, id|
        post "/api/v1/ai_requests", params: { feature: features.fetch(column), column => id }, as: :json
        expect(response).to have_http_status(:not_found), column.to_s
      end

      get "/api/v1/ai_requests/#{request_b.id}"
      expect(response).to have_http_status(:not_found)
      post "/api/v1/ai_requests/#{request_b.id}/feedback", params: { rating: "useful" }, as: :json
      expect(response).to have_http_status(:not_found)
    end

    it "configuração e consumo são só os da organização ativa" do
      get "/api/v1/ai_settings"
      expect(data["monthly_credit_limit"]).not_to eq(77)

      get "/api/v1/ai_usage"
      expect(data["credits_used"]).to eq(0.0)
      expect(data["by_user"]).to be_empty

      get "/api/v1/ai_requests"
      expect(data).to be_empty
    end
  end

  context "Privacidade" do
    it "solicitações, relatórios, incidentes e retenção de outra organização não existem aqui" do
      contact_b = within_tenant(org_b) { create(:contact, name: "Ana B", email: "ana@b.com.br") }
      request_b = within_tenant(org_b) do
        create(:privacy_request, kind: "deletion", identity_verified_at: Time.current, contact_ids: [ contact_b.id ])
      end
      incident_b = within_tenant(org_b) { create(:privacy_incident) }

      get "/api/v1/privacy_requests"
      expect(data).to be_empty
      get "/api/v1/privacy_incidents"
      expect(data).to be_empty
      url = "/api/v1/privacy_requests/#{request_b.id}"
      [ -> { get url }, -> { get "#{url}/matches" }, -> { get "#{url}/report_download" }, -> { post "#{url}/report" },
        -> { post "#{url}/suppress" }, -> { post "#{url}/anonymize", params: { confirmation: "Ana B" }, as: :json },
        -> { get "/api/v1/privacy_incidents/#{incident_b.id}" } ].each do |call|
        call.call
        expect(response).to have_http_status(:not_found)
      end
      expect(within_tenant(org_b) { contact_b.reload }).not_to be_anonymized

      # Solicitação da A com o mesmo e-mail não localiza o contato da B.
      request_a = within_tenant(org_a) { create(:privacy_request, subject_email: "ana@b.com.br") }
      get "/api/v1/privacy_requests/#{request_a.id}/matches"
      expect(data["contacts"]).to be_empty
    end
  end

  it "ignora organization_id enviado pelo cliente" do
    patch "/api/v1/organization", params: { name: "Renomeada", organization_id: org_b.id }, as: :json
    expect(response).to have_http_status(:ok)
    expect(org_a.reload.name).to eq("Renomeada")
    expect(org_b.reload.name).to eq("Org B")
  end
end

RSpec.describe "Escopo de tenant no modelo" do
  let!(:org_a) { create_organization(name: "Org A") }
  let!(:org_b) { create_organization(name: "Org B") }

  it "falha (em vez de vazar) quando consultado sem organização definida" do
    expect { Role.count }.to raise_error(ActsAsTenant::Errors::NoTenantSet)
    expect { Membership.first }.to raise_error(ActsAsTenant::Errors::NoTenantSet)
    expect { Invitation.all.to_a }.to raise_error(ActsAsTenant::Errors::NoTenantSet)
  end

  it "só enxerga registros da organização ativa" do
    within_tenant(org_a) do
      expect(Role.pluck(:organization_id).uniq).to eq([ org_a.id ])
      expect { Role.find(role_in(org_b, "admin").id) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  it "o banco rejeita participação com função de outra organização (FK composta)" do
    user = create(:user)
    role_b = role_in(org_b, "viewer")
    expect do
      ActsAsTenant.without_tenant do
        Membership.insert!({ organization_id: org_a.id, user_id: user.id, role_id: role_b.id,
                             status: "active", created_at: Time.current, updated_at: Time.current })
      end
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end
end
