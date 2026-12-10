require "rails_helper"

RSpec.describe Ai::Usage do
  let!(:org) { create_organization }
  let(:sdr) { create(:user, name: "Bruna Lima") }
  let(:other) { create(:user, name: "Carlos Dias") }

  before do
    add_member(org, user: sdr)
    add_member(org, user: other)
    enable_ai(org, monthly_credit_limit: 500, user_daily_limit: 40)
  end

  def usage(month: Date.new(2026, 12, 1), user: nil)
    within_tenant(org) { described_class.call(organization: org, month: month, user: user) }
  end

  it "conta no mês do fuso da organização (31/12 às 23h30 em São Paulo é dezembro)" do
    late = ActiveSupport::TimeZone["America/Sao_Paulo"].local(2026, 12, 31, 23, 30)
    within_tenant(org) { create(:ai_request, user: sdr, cost_micros: 20_000, created_at: late) }

    expect(usage[:credits_used]).to eq(2.0)
    expect(usage(month: Date.new(2027, 1, 1))[:credits_used]).to eq(0.0)
  end

  it "reaproveitado soma pedido e não crédito" do
    within_tenant(org) do
      original = create(:ai_request, user: sdr, cost_micros: 30_000, created_at: Time.zone.local(2026, 12, 10, 15))
      create(:ai_request, user: sdr, reused_from: original, created_at: Time.zone.local(2026, 12, 10, 16))
    end

    row = usage[:by_feature].find { |item| item[:feature] == "lead_summary" }
    expect(row).to include(requests: 2, credits: 3.0)
    expect(usage[:by_user]).to eq([ { user: { id: sdr.id, name: "Bruna Lima" }, requests: 2, credits: 3.0 } ])
  end

  it "% útil só entre os avaliados e % usados sobre os pedidos com resultado" do
    at = Time.zone.local(2026, 12, 5, 15)
    within_tenant(org) do
      create(:ai_request, user: sdr, created_at: at, feedback: "useful", applied_at: at)
      create(:ai_request, user: sdr, created_at: at, feedback: "not_useful")
      create(:ai_request, user: sdr, created_at: at)
      create(:ai_request, user: sdr, created_at: at)
    end

    row = usage[:by_feature].find { |item| item[:feature] == "lead_summary" }
    expect(row).to include(requests: 4, rated: 2, useful_rate: 0.5, applied_rate: 0.25)
  end

  it "traz limite, reservas abertas e o consumo de hoje da pessoa" do
    within_tenant(org) do
      create(:ai_request, user: sdr, status: "running", reserved_micros: 40_000)
      create(:ai_request, user: sdr)
    end

    result = usage(month: Time.current.in_time_zone(org.timezone).to_date, user: sdr)
    expect(result).to include(credit_limit: 500, credits_reserved: 4.0)
    expect(result[:me]).to eq(requests_today: 2, daily_limit: 40)
  end

  it "com mine_only: por recurso e por pessoa só os pedidos de quem pergunta" do
    at = Time.zone.local(2026, 12, 5, 15)
    within_tenant(org) do
      create(:ai_request, user: sdr, created_at: at, cost_micros: 10_000)
      create(:ai_request, user: other, created_at: at, cost_micros: 50_000)
    end

    all = usage(user: sdr)
    mine = within_tenant(org) { described_class.call(organization: org, month: Date.new(2026, 12, 1), user: sdr, mine_only: true) }

    expect(all[:by_user].size).to eq(2)
    expect(mine[:by_user].map { |row| row[:user][:id] }).to eq([ sdr.id ])
    expect(mine[:by_feature].sum { |row| row[:requests] }).to eq(1)
    expect(mine).to include(credits_used: 1.0, credit_limit: nil, credits_reserved: nil)
  end
end
