require "rails_helper"

RSpec.describe Analytics::Counter do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let(:other_sdr) { create(:user) }
  let(:executive) { create(:user) }
  let(:zone) { "America/Sao_Paulo" }
  let(:november) { Analytics::Period.parse({ from: "2026-11-01", to: "2026-11-30" }, time_zone: zone) }
  let(:december) { Analytics::Period.parse({ from: "2026-12-01", to: "2026-12-31" }, time_zone: zone) }

  around { |example| within_tenant(org) { example.run } }

  before do
    add_member(org, user: sdr)
    add_member(org, user: other_sdr)
    add_member(org, user: executive, role: "account_executive")
  end

  def at(text) = Time.zone.parse(text)
  def mid_december(&) = travel_to(at("2026-12-15 12:00 -03:00"), &)
  def count(period, user = sdr, ids: [ user.id ]) = described_class.call(period: period, user_ids: ids).fetch(user.id, {})

  it "conta a atividade no mês do fuso da organização (23h30 de 30/11 é novembro)" do
    create(:activity, lead: create(:lead), user: sdr, kind: "call", occurred_at: at("2026-11-30 23:30 -03:00"))

    expect(count(november)).to include("activities" => 1, "calls" => 1)
    expect(count(december)["activities"].to_i).to eq(0)
  end

  it "tarefa só conta quando concluída, no dia da conclusão" do
    lead = create(:lead)
    create(:activity, lead: lead, user: sdr, kind: "task", due_at: at("2026-11-10 10:00 -03:00"))
    create(:activity, lead: lead, user: sdr, kind: "task", due_at: at("2026-11-10 10:00 -03:00"),
      completed_at: at("2026-12-02 09:00 -03:00"))

    expect(count(november)["activities"].to_i).to eq(0)
    expect(count(december)["activities"]).to eq(1)
  end

  it "conversão conta para o dono do momento, mesmo trocado depois" do
    lead = create(:lead, owner: sdr)
    travel_to(at("2026-12-03 10:00 -03:00")) { lead.update!(pipeline_stage: PipelineStage.find_by!(kind: "won")) }
    lead.update!(owner: other_sdr)

    expect(count(december)["leads_converted"]).to eq(1)
    expect(count(december, other_sdr)["leads_converted"].to_i).to eq(0)
  end

  it "reunião agendada conta na criação e realizada no mês do horário" do
    travel_to(at("2026-11-20 10:00 -03:00")) do
      create(:meeting, lead: create(:lead), booked_by: sdr, assigned_to: executive,
        scheduled_at: at("2026-12-02 10:00 -03:00"))
    end
    mid_december { Meeting.sole.update!(status: "held") }

    expect(count(november)).to include("meetings_booked" => 1)
    expect(count(november)["meetings_held"].to_i).to eq(0)
    expect(count(december)).to include("meetings_held" => 1)
    expect(count(december)["meetings_booked"].to_i).to eq(0)
  end

  it "executivo: recebidas ignoram canceladas e realizadas contam só as held" do
    mid_december do
      [ %w[held 2026-12-02], %w[no_show 2026-12-03], %w[canceled 2026-12-04], %w[scheduled 2026-12-20] ].each do |status, day|
        create(:meeting, lead: create(:lead), booked_by: sdr, assigned_to: executive,
          scheduled_at: at("#{day} 10:00 -03:00"), status: status, canceled_reason: ("Desistiu" if status == "canceled"))
      end
    end

    expect(count(december, executive)).to include("meetings_received" => 3, "meetings_attended" => 1)
  end

  it "carteira: em andamento, recebidos no período e sem atividade há 7 dias" do
    travel_to(at("2026-11-25 10:00 -03:00")) { create(:lead, owner: sdr) }
    mid_december do
      create(:lead, owner: sdr, last_activity_at: 1.day.ago)
      other = create(:lead, owner: other_sdr)
      other.update!(owner: sdr)

      expect(count(december)).to include("open_leads" => 3, "leads_received" => 2, "stale_leads" => 1)
    end
  end

  it "com :all devolve todas as pessoas" do
    create(:activity, lead: create(:lead), user: sdr, kind: "note", occurred_at: at("2026-12-02 10:00 -03:00"))
    create(:activity, lead: create(:lead), user: other_sdr, kind: "note", occurred_at: at("2026-12-02 10:00 -03:00"))

    result = described_class.call(period: december, user_ids: :all)
    expect(result.transform_values { _1["activities"] }).to include(sdr.id => 1, other_sdr.id => 1)
  end
end
