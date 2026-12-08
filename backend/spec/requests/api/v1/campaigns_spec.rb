require "rails_helper"

RSpec.describe "Campanhas e inscrições", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdr) { create(:user, name: "Sofia SDR") }
  let(:other_sdr) { create(:user, name: "Sérgio SDR") }
  let!(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:cadence) { build_cadence(org, steps: [ email_step, email_step(wait_days: 2) ]) }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
  end

  def lead_for(owner, email) = within_tenant(org) { create(:lead, owner: owner, contact: create(:contact, email: email)) }

  context "como gestor" do
    before { sign_in_to(org, manager) }

    it "cria a campanha em rascunho" do
      post "/api/v1/campaigns", params: { name: "Black Friday", description: "Leads do evento", cadence_id: cadence.id },
        as: :json

      expect(response).to have_http_status(:created)
      expect(data).to include("name" => "Black Friday", "status" => "draft")
      expect(data["cadence"]).to include("id" => cadence.id, "name" => "Outbound")
      expect(data["owner"]).to include("id" => manager.id)
    end

    it "mostra e renomeia a campanha" do
      campaign = build_campaign(org, cadence: cadence, status: "draft")
      get "/api/v1/campaigns/#{campaign.id}"
      expect(data).to include("id" => campaign.id, "status" => "draft")
      expect(data["summary"]).to include("enrolled" => 0, "reply_rate" => nil)

      patch "/api/v1/campaigns/#{campaign.id}", params: { name: "Evento de março" }, as: :json
      expect(response).to have_http_status(:ok)
      expect(data["name"]).to eq("Evento de março")
    end

    it "pré-visualiza os leads sem inscrever" do
      campaign = build_campaign(org, cadence: cadence)
      leads = [ lead_for(sdr, "a@x.com"), lead_for(sdr, "b@x.com") ]
      within_tenant(org) { leads[1].contact.update!(email: nil) }

      post "/api/v1/campaigns/#{campaign.id}/preview_leads", params: { lead_ids: leads.map(&:id) }, as: :json
      expect(data).to eq("added" => 1, "skipped" => { "not_eligible" => [ leads[1].id ] })
      expect(within_tenant(org) { campaign.enrollments.count }).to eq(0)
    end

    it "adiciona leads da lista" do
      campaign = build_campaign(org, cadence: cadence)
      leads = [ lead_for(sdr, "a@x.com"), lead_for(sdr, "b@x.com") ]
      within_tenant(org) { leads[1].contact.update!(email: nil) }

      post "/api/v1/campaigns/#{campaign.id}/add_leads", params: { lead_ids: leads.map(&:id) }, as: :json
      expect(response).to have_http_status(:ok)
      expect(data["added"]).to eq(1)
      expect(within_tenant(org) { campaign.enrollments.count }).to eq(1)
    end

    it "inicia, pausa, retoma e encerra" do
      campaign = build_campaign(org, cadence: cadence, status: "draft")
      enroll(org, campaign, lead_for(sdr, "a@x.com"))

      post "/api/v1/campaigns/#{campaign.id}/status", params: { status: "running" }, as: :json
      expect(data).to include("status" => "running")
      expect(data["started_at"]).to be_present

      post "/api/v1/campaigns/#{campaign.id}/status", params: { status: "paused" }, as: :json
      expect(data["status"]).to eq("paused")
      post "/api/v1/campaigns/#{campaign.id}/status", params: { status: "running" }, as: :json
      expect(data["status"]).to eq("running")

      post "/api/v1/campaigns/#{campaign.id}/status", params: { status: "finished" }, as: :json
      expect(data["status"]).to eq("finished")
      expect(within_tenant(org) { campaign.enrollments.sole }).to have_attributes(status: "stopped",
        stop_reason: "campaign_finished")
    end

    it "não inicia com cadência em rascunho", openapi: false do
      draft_cadence = build_cadence(org, steps: [ email_step ], status: "draft")
      campaign = build_campaign(org, cadence: draft_cadence, status: "draft")
      post "/api/v1/campaigns/#{campaign.id}/status", params: { status: "running" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "mostra os resultados" do
      campaign = build_campaign(org, cadence: cadence)
      enroll(org, campaign, lead_for(sdr, "a@x.com"))
      get "/api/v1/campaigns/#{campaign.id}/stats"
      expect(response).to have_http_status(:ok)
      expect(data).to include("enrolled" => 1)
    end

    it "lista com o resumo" do
      campaign = build_campaign(org, cadence: cadence)
      enroll(org, campaign, lead_for(sdr, "a@x.com"))
      get "/api/v1/campaigns"
      expect(data.sole).to include("id" => campaign.id)
      expect(data.sole["summary"]).to include("enrolled" => 1)
    end

    it "a cadência usada por campanha iniciada fica travada" do
      build_campaign(org, cadence: cadence)
      get "/api/v1/cadences/#{cadence.id}"
      expect(data).to include("locked" => true, "campaigns_count" => 1)

      patch "/api/v1/cadences/#{cadence.id}", params: { steps: [ email_step ] }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "não vê campanha de outra organização", openapi: false do
      other = create_organization
      foreign_cadence = build_cadence(other, steps: [ email_step ])
      foreign = build_campaign(other, cadence: foreign_cadence, status: "draft")
      get "/api/v1/campaigns/#{foreign.id}"
      expect(response).to have_http_status(:not_found)
    end
  end

  context "como SDR" do
    let!(:campaign) { build_campaign(org, cadence: cadence) }
    let!(:mine) { enroll(org, campaign, lead_for(sdr, "a@x.com")).first }
    let!(:theirs) { enroll(org, campaign, lead_for(other_sdr, "b@x.com")).first }

    before { sign_in_to(org, sdr) }

    it "vê a campanha mas não a altera", openapi: false do
      get "/api/v1/campaigns/#{campaign.id}"
      expect(response).to have_http_status(:ok)
      post "/api/v1/campaigns/#{campaign.id}/status", params: { status: "paused" }, as: :json
      expect(response).to have_http_status(:forbidden)
      post "/api/v1/campaigns", params: { name: "Minha", cadence_id: cadence.id }, as: :json
      expect(response).to have_http_status(:forbidden)
    end

    it "lista só as inscrições dos próprios leads" do
      get "/api/v1/cadence_enrollments", params: { campaign_id: campaign.id }
      expect(data.map { |row| row["id"] }).to eq([ mine.id ])
      expect(data.sole).to include("status" => "active")
      expect(data.sole["next_step"]).to include("position" => 1, "kind" => "email")
    end

    it "pausa, retoma e encerra a cadência do próprio lead" do
      post "/api/v1/cadence_enrollments/#{mine.id}/status", params: { status: "paused" }, as: :json
      expect(data["status"]).to eq("paused")
      post "/api/v1/cadence_enrollments/#{mine.id}/status", params: { status: "active" }, as: :json
      expect(data["status"]).to eq("active")
      post "/api/v1/cadence_enrollments/#{mine.id}/status", params: { status: "stopped" }, as: :json
      expect(data).to include("status" => "stopped", "stop_reason" => "manual")
    end

    it "não mexe na inscrição do lead de outra pessoa", openapi: false do
      post "/api/v1/cadence_enrollments/#{theirs.id}/status", params: { status: "stopped" }, as: :json
      expect(response).to have_http_status(:not_found)
    end
  end
end
