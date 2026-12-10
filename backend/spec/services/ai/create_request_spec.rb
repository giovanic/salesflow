require "rails_helper"

RSpec.describe Ai::CreateRequest do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let(:lead) { within_tenant(org) { create(:lead, owner: sdr, contact: create(:contact, name: "Ana Souza")) } }

  before do
    add_member(org, user: sdr, role: "sdr")
    enable_ai(org)
  end

  def create_request(force: false, params: {}, user: sdr)
    within_tenant(org) do
      Current.set(organization: org, user: user) do
        described_class.call(context: auth_context(user, org), feature: "lead_summary", record_id: lead.id,
          params: params, force: force)
      end
    end
  end

  it "grava o pedido pendente com reserva e enfileira o job" do
    request, reused = nil
    expect { request, reused = create_request }.to have_enqueued_job(Ai::RunRequestJob)

    expect(reused).to be(false)
    expect(request).to have_attributes(status: "pending", feature: "lead_summary", lead_id: lead.id, user_id: sdr.id,
      provider: "sandbox", model: "sandbox")
    expect(request.input_digest).to match(/\A\h{64}\z/)
    expect(request.reserved_micros).to be >= 0
  end

  it "IA desligada não cria nada" do
    org.update!(settings: {})
    expect { create_request }.to raise_error(ApplicationError::BusinessRule) { |e| expect(e.code).to eq("ai_disabled") }
    expect(within_tenant(org) { AiRequest.count }).to eq(0)
  end

  it "reaproveita o resultado do mesmo contexto em 24 h, sem custo e sem job" do
    first, = create_request
    within_tenant(org) { first.update!(status: "succeeded", result: { "resumo" => "x" }, cost_micros: 40_000) }

    reused_request, reused = nil
    expect { reused_request, reused = create_request }.not_to have_enqueued_job(Ai::RunRequestJob)
    expect(reused).to be(true)
    expect(reused_request).to have_attributes(status: "succeeded", reused_from_id: first.id, cost_micros: 0,
      result: { "resumo" => "x" })
  end

  it "não reaproveita quando os dados mudaram ou com force" do
    first, = create_request
    within_tenant(org) { first.update!(status: "succeeded", result: { "resumo" => "x" }) }

    expect { create_request(force: true) }.to have_enqueued_job(Ai::RunRequestJob)
    within_tenant(org) { lead.update!(notes: "Mudou") }
    _, reused = create_request
    expect(reused).to be(false)
  end

  it "lead que a pessoa não vê é 404" do
    other = create(:user)
    add_member(org, user: other, role: "sdr")
    expect { create_request(user: other) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "recurso desconhecido é erro de validação" do
    expect do
      within_tenant(org) do
        described_class.call(context: auth_context(sdr, org), feature: "chat", record_id: lead.id)
      end
    end.to raise_error(ApplicationError::BusinessRule) { |e| expect(e.code).to eq("validation_failed") }
  end
end
