require "rails_helper"

RSpec.describe Ai::Context::AnalyticsSnapshot do
  let(:manager) { create(:user, name: "Gestora Zélia") }
  let!(:org) { create_organization(owner: manager) }
  let(:bruna) { create(:user, name: "Bruna Lima", email: "bruna@cliente.com.br") }
  let(:carlos) { create(:user, name: "Carlos Dias", email: "carlos@cliente.com.br") }

  before do
    add_member(org, user: bruna)
    add_member(org, user: carlos)
    within_tenant(org) do
      team = create(:team, name: "Inbound")
      [ carlos, bruna ].each { |user| TeamMembership.create!(team: team, user: user) }
      lead = create(:lead, owner: bruna)
      create(:activity, lead: lead, user: carlos, kind: "call", subject: "Ligação", occurred_at: Time.current)
      create(:activity, lead: lead, user: bruna, kind: "call", subject: "Ligação", occurred_at: 40.days.ago)
    end
  end

  def snapshot(team_id: nil)
    within_tenant(org) do
      context = auth_context(manager, org)
      period = Analytics::Period.parse({}, time_zone: org.timezone)
      described_class.call(context, period: period, audience: Analytics::Audience.new(context: context, team_id: team_id))
    end
  end

  it "troca as pessoas por P1, P2… em ordem de nome e guarda o mapa com os ids" do
    data, pessoas = snapshot

    expect(pessoas).to eq("P1" => bruna.id, "P2" => carlos.id)
    expect(data["pessoas"].map { |row| row["pessoa"] }).to eq(%w[P1 P2])
    expect(data["pessoas"].last.dig("indicadores", "calls")).to eq(1)
  end

  it "não leva nome nem e-mail de ninguém" do
    data, = snapshot
    text = data.to_json

    [ bruna, carlos, manager ].each do |user|
      expect(text).not_to include(user.name)
      expect(text).not_to include(user.email)
    end
  end

  it "compara com o período anterior de mesmo tamanho" do
    data, = snapshot
    today = Time.current.in_time_zone(org.timezone).to_date

    expect(data.dig("periodo", "inicio")).to eq(today.beginning_of_month.iso8601)
    expect(data["anterior"]).to include("inicio", "fim", "totais")
    expect(data.dig("anterior", "fim")).to eq((today.beginning_of_month - 1).iso8601)
  end
end
