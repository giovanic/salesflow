require "rails_helper"

RSpec.describe Ai::RunRequest do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let(:other_sdr) { create(:user) }
  let(:lead) { within_tenant(org) { create(:lead, owner: sdr, contact: create(:contact, name: "Ana Souza")) } }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
    enable_ai(org)
  end

  def pending_request(params: {})
    within_tenant(org) do
      Current.set(organization: org, user: sdr) do
        Ai::CreateRequest.call(context: auth_context(sdr, org), feature: "lead_summary", record_id: lead.id, params: params).first
      end
    end
  end

  def run(request) = within_tenant(org) { described_class.call(request.reload) }

  it "chama o provedor, valida a saída e grava o consumo" do
    request = run(pending_request)

    expect(request).to have_attributes(status: "succeeded", error_code: nil, reserved_micros: 0, model: "sandbox")
    expect(request.result["resumo"]).to include("Ana Souza")
    expect(request.input_tokens).to be_positive
    expect(request.output_tokens).to eq(200)
    expect(request.latency_ms).to be >= 0
    expect(request.finished_at).to be_present
  end

  it "provedor fora do ar vira falha e libera a reserva" do
    request = run(pending_request(params: { "instrucao" => "[sandbox:falha]" }))
    expect(request).to have_attributes(status: "failed", error_code: "provider_unavailable", reserved_micros: 0, result: nil)
  end

  it "recusa do modelo vira refused" do
    request = run(pending_request(params: { "instrucao" => "[sandbox:recusa]" }))
    expect(request).to have_attributes(status: "refused", error_code: "refused")
  end

  it "saída fora do esquema não é gravada" do
    request = run(pending_request(params: { "instrucao" => "[sandbox:invalido]" }))
    expect(request).to have_attributes(status: "failed", error_code: "invalid_output", result: nil)
  end

  it "quem perdeu o acesso ao lead entre o pedido e o job não recebe o resultado" do
    request = pending_request
    within_tenant(org) { lead.update!(owner: other_sdr) }

    expect(run(request)).to have_attributes(status: "failed", error_code: "forbidden", result: nil, reserved_micros: 0)
  end

  it "executa uma vez só, mesmo com o job repetido" do
    request = pending_request
    expect_any_instance_of(Llm::Sandbox).to receive(:generate).once.and_call_original
    run(request)
    run(request)
  end
end
