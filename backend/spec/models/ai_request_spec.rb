require "rails_helper"

RSpec.describe AiRequest do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }

  around { |example| within_tenant(org) { example.run } }

  before { add_member(org, user: sdr, role: "sdr") }

  it "aceita só recursos, situações e avaliações conhecidos" do
    expect(build(:ai_request, user: sdr, feature: "chat")).not_to be_valid
    expect(build(:ai_request, user: sdr, status: "done")).not_to be_valid
    expect(build(:ai_request, user: sdr, feedback: "talvez")).not_to be_valid
    expect(build(:ai_request, user: sdr, feedback: "useful")).to be_valid
  end

  it "o banco recusa recurso desconhecido" do
    request = create(:ai_request, user: sdr)
    expect { request.update_column(:feature, "chat") }.to raise_error(ActiveRecord::StatementInvalid, /ai_requests_feature_check/)
  end

  it "excluir o lead apaga o que a IA disse sobre ele" do
    lead = create(:lead, owner: sdr)
    create(:ai_request, user: sdr, lead: lead)
    expect { lead.destroy! }.to change(AiRequest, :count).by(-1)
  end

  it "o mês é contado no fuso da organização" do
    late_december = Time.find_zone("America/Sao_Paulo").local(2026, 12, 31, 23, 30)
    january = Time.find_zone("America/Sao_Paulo").local(2027, 1, 1, 0, 30)
    december_request = create(:ai_request, user: sdr, created_at: late_december)
    create(:ai_request, user: sdr, created_at: january)

    expect(AiRequest.in_month(org, Date.new(2026, 12, 1))).to contain_exactly(december_request)
  end

  it "converte custo em créditos (1 crédito = US$ 0,01)" do
    expect(build(:ai_request, cost_micros: 125_000).credits).to eq(12.5)
  end
end
