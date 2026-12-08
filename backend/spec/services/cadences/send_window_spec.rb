require "rails_helper"

RSpec.describe Cadences::SendWindow do
  WindowConfig = Struct.new(:send_days, :send_start_minute, :send_end_minute, keyword_init: true)

  let(:zone) { "America/Sao_Paulo" }
  let(:cadence) { WindowConfig.new(send_days: [ 1, 2, 3, 4, 5 ], send_start_minute: 9 * 60, send_end_minute: 18 * 60) }
  let(:window) { described_class.new(cadence, zone) }

  def at(text) = ActiveSupport::TimeZone[zone].parse(text)

  it "mantém o horário dentro da janela" do
    expect(window.next_open_at(at("2026-12-09 10:00"))).to eq(at("2026-12-09 10:00"))
  end

  it "sexta às 20h vai para segunda às 9h" do
    expect(window.next_open_at(at("2026-12-11 20:00"))).to eq(at("2026-12-14 09:00"))
  end

  it "sábado às 10h vai para segunda às 9h" do
    expect(window.next_open_at(at("2026-12-12 10:00"))).to eq(at("2026-12-14 09:00"))
  end

  it "antes da abertura vai para a abertura do mesmo dia" do
    expect(window.next_open_at(at("2026-12-09 07:30"))).to eq(at("2026-12-09 09:00"))
  end

  it "o fim da janela já está fora" do
    expect(window.next_open_at(at("2026-12-09 18:00"))).to eq(at("2026-12-10 09:00"))
  end

  it "considera o fuso da organização, não o UTC" do
    # 23h30 de quarta em São Paulo = 02h30 de quinta em UTC: a próxima abertura é quinta 9h (São Paulo).
    utc = Time.utc(2026, 12, 10, 2, 30)
    expect(window.next_open_at(utc)).to eq(at("2026-12-10 09:00"))
  end

  it "janela todos os dias o dia inteiro nunca adia" do
    always = WindowConfig.new(send_days: (0..6).to_a, send_start_minute: 0, send_end_minute: 24 * 60)
    time = at("2026-12-13 03:00")
    expect(described_class.new(always, zone).next_open_at(time)).to eq(time)
  end
end
