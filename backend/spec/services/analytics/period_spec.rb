require "rails_helper"

RSpec.describe Analytics::Period do
  let(:zone) { "America/Sao_Paulo" }

  it "converte as datas para o intervalo no fuso da organização" do
    period = described_class.parse({ from: "2026-11-01", to: "2026-11-30" }, time_zone: zone)

    expect(period.range.begin).to eq(Time.utc(2026, 11, 1, 3))
    expect(period.range.end).to eq(Time.utc(2026, 12, 1, 3))
    expect(period.range).to be_exclude_end
    expect(period).to be_month
    expect(period).not_to be_week
  end

  it "reconhece uma semana de segunda a domingo" do
    period = described_class.parse({ from: "2026-11-30", to: "2026-12-06" }, time_zone: zone)
    expect(period).to be_week
    expect(period).not_to be_month
  end

  it "usa o mês atual sem datas" do
    travel_to Time.utc(2026, 12, 1, 2) do # 30/11 23h em São Paulo
      period = described_class.parse({}, time_zone: zone)
      expect([ period.from, period.to ]).to eq([ Date.new(2026, 11, 1), Date.new(2026, 11, 30) ])
    end
  end

  it "recusa período invertido, longo demais ou data inválida" do
    [
      { from: "2026-12-10", to: "2026-12-01" },
      { from: "2025-01-01", to: "2026-01-02" },
      { from: "2026-13-01", to: "2026-12-01" }
    ].each do |params|
      expect { described_class.parse(params, time_zone: zone) }
        .to raise_error(ApplicationError) { |error| expect(error.code).to eq("validation_failed") }
    end
    expect { described_class.parse({ from: "2025-01-01", to: "2026-01-01" }, time_zone: zone) }.not_to raise_error
  end

  it "monta o período de uma meta" do
    goal = Struct.new(:period, :starts_on)
    week = described_class.for_goal(goal.new("week", Date.new(2026, 11, 30)), time_zone: zone)
    month = described_class.for_goal(goal.new("month", Date.new(2026, 2, 1)), time_zone: zone)

    expect([ week.from, week.to ]).to eq([ Date.new(2026, 11, 30), Date.new(2026, 12, 6) ])
    expect([ month.from, month.to ]).to eq([ Date.new(2026, 2, 1), Date.new(2026, 2, 28) ])
  end
end
