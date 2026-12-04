require "rails_helper"

RSpec.describe "Metas", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdr) { create(:user, name: "Sofia SDR") }
  let(:other_sdr) { create(:user, name: "Sérgio SDR") }
  let(:team) { within_tenant(org) { create(:team, name: "Sul").tap { _1.team_memberships.create!(user: sdr) } } }
  let(:december) { { period: "month", starts_on: "2026-12-01" } }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
  end

  def goal(**attributes)
    within_tenant(org) do
      Goal.create!(metric: "meetings_held", period: "month", starts_on: Date.new(2026, 12, 1), target: 10, **attributes)
    end
  end

  context "como gestor" do
    before { sign_in_to(org, manager) }

    it "cria metas para pessoa e equipe e lista as do período" do
      post "/api/v1/goals", params: { metric: "meetings_held", target: 12, user_id: sdr.id, **december }, as: :json
      expect(response).to have_http_status(:created)
      expect(data).to include("metric" => "meetings_held", "target" => 12, "period" => "month",
        "starts_on" => "2026-12-01", "team" => nil)
      expect(data["user"]).to include("id" => sdr.id)

      post "/api/v1/goals", params: { metric: "calls", target: 300, team_id: team.id, **december }, as: :json
      expect(response).to have_http_status(:created)

      get "/api/v1/goals", params: december
      expect(data.map { _1["metric"] }).to contain_exactly("meetings_held", "calls")
    end

    it "altera só o alvo e exclui" do
      record = goal(user: sdr)
      patch "/api/v1/goals/#{record.id}", params: { target: 15, metric: "calls" }, as: :json
      expect(data).to include("target" => 15, "metric" => "meetings_held")

      delete "/api/v1/goals/#{record.id}"
      expect(response).to have_http_status(:no_content)
    end

    it "copia as metas do período anterior sem duplicar" do
      goal(user: sdr, starts_on: Date.new(2026, 11, 1))
      goal(team: team, metric: "calls", starts_on: Date.new(2026, 11, 1), target: 200)
      goal(user: sdr, starts_on: Date.new(2026, 12, 1), target: 99)

      post "/api/v1/goals/copy_previous", params: december, as: :json
      expect(data).to eq("copied" => 1)
      post "/api/v1/goals/copy_previous", params: december, as: :json
      expect(data).to eq("copied" => 0)

      get "/api/v1/goals", params: december
      expect(data.map { [ _1["metric"], _1["target"] ] }).to contain_exactly([ "meetings_held", 99 ], [ "calls", 200 ])
    end

    it "excluir a equipe apaga as metas dela", openapi: false do
      goal(team: team)
      delete "/api/v1/teams/#{team.id}"
      expect(within_tenant(org) { Goal.count }).to eq(0)
    end

    it "devolve o catálogo de indicadores em ordem" do
      get "/api/v1/analytics/metrics"
      expect(data.map { _1["key"] }).to eq(%w[activities calls meetings_booked meetings_held leads_converted
        meetings_received meetings_attended])
      expect(data.first).to eq("key" => "activities", "label" => "Atividades registradas")
    end
  end

  context "como SDR" do
    before { sign_in_to(org, sdr) }

    it "vê só as próprias metas e as da própria equipe", openapi: false do
      mine = goal(user: sdr)
      team_goal = goal(team: team)
      goal(user: other_sdr)
      goal(team: within_tenant(org) { create(:team, name: "Norte") })

      get "/api/v1/goals", params: december
      expect(data.map { _1["id"] }).to contain_exactly(mine.id, team_goal.id)
    end

    it "não cria nem copia metas", openapi: false do
      post "/api/v1/goals", params: { metric: "calls", target: 1, user_id: sdr.id, **december }, as: :json
      expect(response).to have_http_status(:forbidden)
      post "/api/v1/goals/copy_previous", params: december, as: :json
      expect(response).to have_http_status(:forbidden)
    end
  end

  it "meta de outra organização não existe", openapi: false do
    other_org = create_organization
    foreign = within_tenant(other_org) do
      user = create(:user)
      Membership.create!(user: user, role: Role.find_by!(key: "sdr"))
      Goal.create!(metric: "calls", period: "month", starts_on: Date.new(2026, 12, 1), target: 5, user: user)
    end
    sign_in_to(org, manager)

    patch "/api/v1/goals/#{foreign.id}", params: { target: 1 }, as: :json
    expect(response).to have_http_status(:not_found)
    get "/api/v1/goals", params: december
    expect(data).to eq([])
  end
end
