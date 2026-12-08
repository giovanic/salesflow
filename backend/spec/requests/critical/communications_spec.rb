require "rails_helper"

# Testes críticos 3 a 6 de ponta a ponta, pela API e pelos jobs (sandbox de e-mail).
RSpec.describe "Testes críticos de comunicação", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:contact_a) { within_tenant(org) { create(:contact, name: "Ana", email: "ana@cliente.com.br") } }
  let(:contact_b) { within_tenant(org) { create(:contact, name: "Bia", email: "bia@cliente.com.br") } }
  let!(:lead_a) { within_tenant(org) { create(:lead, contact: contact_a, owner: owner) } }
  let!(:lead_b) { within_tenant(org) { create(:lead, contact: contact_b, owner: owner) } }

  before do
    sign_in_to(org, owner)
    post "/api/v1/channel_accounts", params: { channel: "email", provider: "sandbox", name: "Sandbox", default: true,
      settings: { from_address: "vendas@empresa.com.br", from_name: "Vendas" } }, as: :json
    post "/api/v1/cadences", params: { name: "Outbound", status: "active", send_days: (0..6).to_a,
      send_start_minute: 0, send_end_minute: 1440, steps: [ email_step, email_step(wait_days: 2, subject: "Retomando") ] },
      as: :json
    cadence_id = data["id"]
    post "/api/v1/campaigns", params: { name: "Evento", cadence_id: cadence_id }, as: :json
    @campaign_id = data["id"]
    post "/api/v1/campaigns/#{@campaign_id}/status", params: { status: "running" }, as: :json
    perform_enqueued_jobs do
      post "/api/v1/campaigns/#{@campaign_id}/add_leads", params: { lead_ids: [ lead_a.id, lead_b.id ] }, as: :json
    end
  end

  def tick_after(duration)
    travel duration do
      perform_enqueued_jobs { Cadences::TickJob.perform_now }
    end
  end

  def deliveries_to(address) = ActionMailer::Base.deliveries.select { |mail| mail.to == [ address ] }

  it "3: descadastro pelo link do e-mail bloqueia os passos seguintes" do
    expect(deliveries_to("ana@cliente.com.br").size).to eq(1)
    link = deliveries_to("ana@cliente.com.br").first.text_part.decoded[%r{/descadastro/(\S+)}, 1]

    post "/api/v1/unsubscribe/#{link}"
    expect(response).to have_http_status(:ok)

    tick_after(3.days)
    expect(deliveries_to("ana@cliente.com.br").size).to eq(1)
    expect(deliveries_to("bia@cliente.com.br").size).to eq(2)
  end

  it "4: resposta interrompe a sequência" do
    sent = within_tenant(org) { Message.outbound.find_by!(to_address: "ana@cliente.com.br") }
    within_tenant(org) do
      Messaging::RecordInbound.call(account: sent.channel_account, channel: "email", from_address: "ana@cliente.com.br",
        body: "Pode me ligar", external_id: "<resp@cliente>", in_reply_to: sent.email_message_id, received_at: Time.current)
    end

    tick_after(3.days)

    expect(deliveries_to("ana@cliente.com.br").size).to eq(1)
    get "/api/v1/cadence_enrollments", params: { lead_id: lead_a.id }
    expect(data.sole).to include("status" => "stopped", "stop_reason" => "replied")
  end

  it "5: tick e jobs repetidos não duplicam passos nem e-mails" do
    travel 3.days do
      perform_enqueued_jobs do
        3.times { Cadences::TickJob.perform_now }
        within_tenant(org) { CadenceEnrollment.find_each { |e| RunEnrollmentJob.perform_now(org.id, e.id) } }
      end
    end
    expect(deliveries_to("ana@cliente.com.br").size).to eq(2)
    expect(within_tenant(org) { CadenceStepRun.count }).to eq(4)
  end

  it "6: provedor fora do ar não perde a mensagem e ela sai quando volta" do
    calls = 0
    allow_any_instance_of(Channels::Sandbox).to receive(:deliver).and_wrap_original do |original, message|
      calls += 1
      raise Channels::Errors::Transient, "timeout" if calls == 1

      original.call(message)
    end

    travel 2.days + 1.minute do
      perform_enqueued_jobs { Cadences::TickJob.perform_now }
    end
    pending = within_tenant(org) { Message.outbound.where(status: "queued").to_a }
    expect(pending.size).to eq(1)

    travel 2.days + 10.minutes do
      perform_enqueued_jobs { Communications::SweepJob.perform_now }
    end
    expect(pending.first.reload.status).to eq("sent")
    expect(within_tenant(org) { Message.outbound.where(status: "sent").count }).to eq(4)
  end
end
