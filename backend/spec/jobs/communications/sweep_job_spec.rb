require "rails_helper"

RSpec.describe Communications::SweepJob do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:contact) { within_tenant(org) { create(:contact, email: "ana@cliente.com.br") } }

  def message(key)
    within_tenant(org) do
      Messaging::Enqueue.call(contact: contact, lead: nil, channel: "email", account: account, subject: "Oi", body: "Oi",
        idempotency_key: key)
    end
  end

  before { clear_enqueued_jobs }

  it "reenfileira mensagens na fila vencidas e ignora as recém-criadas e as de conta em erro" do
    due = message("a")
    fresh = message("b")
    held = message("c")
    other_account = within_tenant(org) { create(:channel_account, status: "error") }
    within_tenant(org) do
      Message.where(id: due.id).update_all(updated_at: 2.minutes.ago, next_attempt_at: 1.minute.ago)
      Message.where(id: held.id).update_all(updated_at: 2.minutes.ago, channel_account_id: other_account.id)
      Message.where(id: fresh.id).update_all(next_attempt_at: 5.minutes.from_now, updated_at: 2.minutes.ago)
    end
    clear_enqueued_jobs

    described_class.perform_now

    ids = enqueued_jobs.select { |job| job["job_class"] == "DeliverMessageJob" }.map { |job| job["arguments"].last }
    expect(ids).to eq([ due.id ])
  end

  it "devolve à fila a mensagem presa em envio há mais de 10 minutos e ela sai uma vez" do
    stuck = message("a")
    within_tenant(org) { Message.where(id: stuck.id).update_all(status: "sending", updated_at: 11.minutes.ago) }
    recent = message("b")
    within_tenant(org) { Message.where(id: recent.id).update_all(status: "sending", updated_at: 1.minute.ago) }

    perform_enqueued_jobs(only: DeliverMessageJob) { described_class.perform_now }

    expect(stuck.reload.status).to eq("sent")
    expect(recent.reload.status).to eq("sending")
    expect(ActionMailer::Base.deliveries.size).to eq(1)
  end

  it "reprocessa eventos de webhook pendentes há mais de 2 minutos e os presos em processamento" do
    whatsapp = within_tenant(org) { create(:channel_account, :whatsapp_sandbox) }
    pending, recent, stuck = within_tenant(org) do
      %w[a b c].map do |id|
        WebhookEvent.create!(channel_account: whatsapp, provider: "whatsapp_cloud", external_id: id, event_type: "status",
          payload: { "id" => id, "status" => "delivered" }, received_at: Time.current)
      end
    end
    within_tenant(org) do
      WebhookEvent.where(id: pending.id).update_all(updated_at: 3.minutes.ago)
      WebhookEvent.where(id: stuck.id).update_all(status: "processing", updated_at: 11.minutes.ago)
    end
    clear_enqueued_jobs

    described_class.perform_now

    ids = enqueued_jobs.select { |job| job["job_class"] == "ProcessWebhookEventJob" }.map { |job| job["arguments"].last }
    expect(ids).to contain_exactly(pending.id, stuck.id)
    expect(stuck.reload.status).to eq("pending")
    expect(recent.reload.status).to eq("pending")
  end

  it "está agendado a cada minuto no sidekiq-cron" do
    schedule = YAML.load_file(Rails.root.join("config/schedule.yml"))
    entry = schedule.values.find { |job| job["class"] == "Communications::SweepJob" }
    expect(entry).to include("cron" => "* * * * *")
  end
end
