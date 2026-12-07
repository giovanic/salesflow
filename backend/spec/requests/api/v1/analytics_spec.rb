require "rails_helper"

RSpec.describe "Indicadores", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdr) { create(:user, name: "Ana SDR") }
  let(:other_sdr) { create(:user, name: "Bruno SDR") }
  let(:executive) { create(:user, name: "Eva Executiva") }
  let(:viewer) { create(:user, name: "Lia Leitora") }
  let(:december) { { from: "2026-12-01", to: "2026-12-31" } }
  let(:team) { within_tenant(org) { create(:team, name: "Sul").tap { _1.team_memberships.create!(user: sdr) } } }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
    add_member(org, user: executive, role: "account_executive")
    add_member(org, user: viewer, role: "viewer")
  end

  around { |example| travel_to(Time.zone.parse("2026-12-15 12:00 -03:00")) { example.run } }

  def at(text) = Time.zone.parse(text)

  def seed!
    within_tenant(org) do
      won = PipelineStage.find_by!(kind: "won")
      lost = PipelineStage.find_by!(kind: "lost")
      ana_lead = create(:lead, owner: sdr, estimated_value: 1000)
      bruno_lead = create(:lead, owner: other_sdr)
      create(:lead, owner: sdr).update!(pipeline_stage: won)
      create(:lead, owner: other_sdr).update!(pipeline_stage: lost, lost_reason: "Sem orçamento")
      create(:activity, lead: ana_lead, user: sdr, kind: "call", occurred_at: at("2026-12-02 10:00 -03:00"))
      create(:activity, lead: bruno_lead, user: other_sdr, kind: "call", occurred_at: at("2026-12-03 10:00 -03:00"))
      create(:meeting, lead: ana_lead, booked_by: sdr, assigned_to: executive,
        scheduled_at: at("2026-12-05 10:00 -03:00"), status: "held")
      create(:meeting, lead: bruno_lead, booked_by: other_sdr, assigned_to: executive,
        scheduled_at: at("2026-12-06 10:00 -03:00"), status: "no_show")
    end
  end

  context "como gestor" do
    before do
      seed!
      sign_in_to(org, manager)
    end

    it "resume a organização no período" do
      get "/api/v1/analytics/summary", params: december

      expect(response).to have_http_status(:ok)
      expect(data["period"]).to eq("from" => "2026-12-01", "to" => "2026-12-31")
      expect(data["totals"]).to include("calls" => 2, "meetings_held" => 1, "leads_converted" => 1)
      expect(data).to include("converted" => 1, "lost" => 1)
      expect(data["lost_reasons"]).to eq([ { "reason" => "Sem orçamento", "count" => 1 } ])
      expect(data["meetings"]).to eq("scheduled" => 0, "held" => 1, "no_show" => 1, "canceled" => 0,
        "attendance_rate" => 0.5)
      expect(json["meta"]).to eq("ignored_filters" => false)
    end

    it "bate com as listas de reuniões e de etapas" do
      get "/api/v1/analytics/summary", params: december
      held = data["meetings"]["held"]
      funnel = data["funnel"].to_h { [ _1["stage"]["id"], _1["count"] ] }

      get "/api/v1/meetings", params: { **december, status: "held" }
      expect(json.dig("meta", "pagination", "total")).to eq(held)

      get "/api/v1/pipeline_stages"
      expect(data.to_h { [ _1["id"], _1["leads_count"].to_i ] }).to eq(funnel)
    end

    it "filtra pela equipe" do
      team
      get "/api/v1/analytics/summary", params: { **december, team_id: team.id }
      expect(data["totals"]).to include("calls" => 1, "meetings_held" => 1)
      expect(data["meetings"]).to include("no_show" => 0)

      get "/api/v1/analytics/productivity", params: { **december, team_id: team.id }
      expect(data.map { _1["user"]["id"] }).to eq([ sdr.id ])
      expect(data.first["team"]).to include("name" => "Sul")
    end

    it "lista produtividade por pessoa, com quem está em equipe ou tem números" do
      team
      get "/api/v1/analytics/productivity", params: december

      names = data.map { _1["user"]["name"] }
      expect(names).to eq([ "Ana SDR", "Bruno SDR", "Eva Executiva" ])
      ana = data.first
      expect(ana["metrics"]).to include("calls" => 1, "meetings_held" => 1, "leads_converted" => 1, "open_leads" => 1)
      expect(data.last["metrics"]).to include("meetings_received" => 2, "meetings_attended" => 1)
    end

    it "traz metas com progresso quando o período é um mês exato" do
      within_tenant(org) do
        Goal.create!(metric: "calls", period: "month", starts_on: Date.new(2026, 12, 1), target: 4, user: sdr)
        Goal.create!(metric: "calls", period: "month", starts_on: Date.new(2026, 12, 1), target: 10, team: team)
      end

      get "/api/v1/analytics/productivity", params: december
      expect(data.first["goals"]).to eq([ { "metric" => "calls", "target" => 4, "progress" => 1, "percent" => 25 } ])

      get "/api/v1/analytics/productivity", params: { from: "2026-12-01", to: "2026-12-10" }
      expect(data.first["goals"]).to eq([])

      get "/api/v1/goals", params: { period: "month", starts_on: "2026-12-01" }
      expect(data.map { [ _1["target"], _1["progress"], _1["percent"] ] }).to contain_exactly([ 4, 1, 25 ], [ 10, 1, 10 ])
    end

    it "mostra quem saiu da organização pelo nome", openapi: false do
      removed = create(:user, name: "Zeca Antigo")
      add_member(org, user: removed, role: "sdr")
      within_tenant(org) do
        create(:activity, lead: create(:lead), user: removed, kind: "call", occurred_at: at("2026-12-04 10:00 -03:00"))
        Membership.find_by!(user: removed).destroy!
      end

      get "/api/v1/analytics/productivity", params: december
      expect(data.map { _1["user"]["name"] }).to include("Zeca Antigo")
    end

    it "o total de convertidos da organização inclui conversões sem dono registrado", openapi: false do
      within_tenant(org) do
        lead = create(:lead, owner: nil)
        lead.update!(pipeline_stage: PipelineStage.find_by!(kind: "won"))
        # Evento anterior à Sprint 3: sem owner_id no metadata.
        HistoryEvent.where(subject: lead, action: "stage_changed").update_all("metadata = metadata - 'owner_id'")
      end

      get "/api/v1/analytics/summary", params: december
      expect(data["converted"]).to eq(2)
      expect(data["totals"]["leads_converted"]).to eq(data["converted"])
    end

    it "pessoa de outra organização não existe no filtro", openapi: false do
      stranger = create(:user, name: "Nome Alheio")
      within_tenant(create_organization) { Membership.create!(user: stranger, role: Role.find_by!(key: "sdr")) }

      get "/api/v1/analytics/productivity", params: { **december, user_id: stranger.id }
      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("Nome Alheio")
    end

    it "recusa período inválido", openapi: false do
      get "/api/v1/analytics/summary", params: { from: "2026-12-10", to: "2026-12-01" }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "SDR vê só os próprios números, mesmo pedindo os de outra pessoa", openapi: false do
    seed!
    sign_in_to(org, sdr)
    get "/api/v1/analytics/summary", params: { **december, user_id: other_sdr.id }

    expect(response).to have_http_status(:ok)
    expect(data["totals"]).to include("calls" => 1, "meetings_held" => 1)
    expect(data["meetings"]).to include("no_show" => 0)
    expect(json["meta"]).to eq("ignored_filters" => true)

    get "/api/v1/analytics/productivity", params: { **december, team_id: team.id }
    expect(data.map { _1["user"]["id"] }).to eq([ sdr.id ])
  end

  it "executivo (só analytics.read) vê a própria linha, mesmo sem números", openapi: false do
    sign_in_to(org, executive)
    get "/api/v1/analytics/productivity", params: december
    expect(data.map { _1["user"]["id"] }).to eq([ executive.id ])
    expect(data.first["metrics"].values.uniq).to eq([ 0 ])
  end

  it "função sem analytics.read não vê indicadores", openapi: false do
    user = create(:user)
    within_tenant(org) { Membership.create!(user: user, role: Role.create!(name: "Só leads", permissions: %w[leads.read])) }
    sign_in_to(org, user)
    get "/api/v1/analytics/summary", params: december
    expect(response).to have_http_status(:forbidden)
  end

  it "não mistura organizações", openapi: false do
    other_org = create_organization
    within_tenant(other_org) do
      intruder = create(:user)
      Membership.create!(user: intruder, role: Role.find_by!(key: "sdr"))
      create(:activity, lead: create(:lead), user: intruder, kind: "call", occurred_at: at("2026-12-02 10:00 -03:00"))
    end
    sign_in_to(org, manager)

    get "/api/v1/analytics/summary", params: december
    expect(data["totals"]["calls"]).to eq(0)
    get "/api/v1/analytics/summary", params: { **december, team_id: within_tenant(other_org) { create(:team).id } }
    expect(response).to have_http_status(:not_found)
  end
end
