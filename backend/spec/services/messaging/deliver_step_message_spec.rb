require "rails_helper"

# Mensagem de passo de cadência na hora da entrega (revisão final da Sprint 4): a fila pode segurar a mensagem
# por horas (limite diário, novas tentativas, conta em erro). Na entrega ela respeita a janela de envio e não
# sai se a cadência já não deveria falar com o contato.
RSpec.describe Messaging::Deliver do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let!(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:contact) { within_tenant(org) { create(:contact, email: "ana@cliente.com.br") } }
  let(:lead) { within_tenant(org) { create(:lead, contact: contact, owner: sdr) } }
  let(:zone) { ActiveSupport::TimeZone["America/Sao_Paulo"] }

  before { add_member(org, user: sdr) }

  def deliver(message) = within_tenant(org) { described_class.call(message: Message.find(message.id)) }
  def queued_message = within_tenant(org) { Message.outbound.sole }

  def reply_from_contact
    within_tenant(org) do
      Messaging::RecordInbound.call(account: account, channel: "email", from_address: "ana@cliente.com.br",
        body: "Tenho interesse", external_id: "<r#{SecureRandom.hex}@x>", received_at: Time.current)
    end
  end

  context "com janela de segunda a sexta, 9h às 18h" do
    let(:cadence) do
      build_cadence(org, steps: [ email_step ], send_days: [ 1, 2, 3, 4, 5 ], send_start_minute: 540, send_end_minute: 1080)
    end

    it "mensagem que ficou na fila até sexta 20h não sai: espera segunda 9h" do
      campaign = build_campaign(org, cadence: cadence)
      travel_to(zone.local(2026, 12, 11, 17, 59)) do
        enrollment = enroll(org, campaign, lead).first
        run_enrollment(org, enrollment)
      end

      travel_to(zone.local(2026, 12, 11, 20, 0)) { deliver(queued_message) }

      expect(queued_message.reload).to have_attributes(status: "queued", attempts: 0)
      expect(queued_message.next_attempt_at).to eq(zone.local(2026, 12, 14, 9, 0))
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "limite diário da caixa segura até a abertura da janela do dia seguinte, não meia-noite" do
      within_tenant(org) { account.update!(daily_limit: 1) }
      campaign = build_campaign(org, cadence: cadence)
      travel_to(zone.local(2026, 12, 9, 10, 0)) do
        within_tenant(org) do
          other = create(:contact, email: "bia@cliente.com.br")
          Messaging::Enqueue.call(contact: other, lead: create(:lead, contact: other), channel: "email", account: account,
            subject: "Oi", body: "Oi", idempotency_key: "antes")
        end
        deliver(within_tenant(org) { Message.find_by!(idempotency_key: "antes") })
        enrollment = enroll(org, campaign, lead).first
        run_enrollment(org, enrollment)
        message = within_tenant(org) { Message.outbound.where.not(step_run_id: nil).sole }
        deliver(message)

        expect(message.reload).to have_attributes(status: "queued")
        expect(message.next_attempt_at).to eq(zone.local(2026, 12, 10, 9, 0))
      end
    end
  end

  context "último passo já executado (inscrição concluída)" do
    let(:cadence) { build_cadence(org, steps: [ email_step ]) }
    let(:campaign) { build_campaign(org, cadence: cadence) }
    let(:enrollment) { enroll(org, campaign, lead).first }

    before { run_enrollment(org, enrollment) }

    it "o contato responde antes da entrega: a mensagem é cancelada" do
      expect(enrollment.reload.status).to eq("completed")
      reply_from_contact
      deliver(queued_message)

      expect(queued_message.reload).to have_attributes(status: "canceled", error_code: "enrollment_stopped")
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "o lead é ganho antes da entrega: a mensagem é cancelada" do
      within_tenant(org) { lead.update!(pipeline_stage: PipelineStage.find_by!(kind: "won")) }
      deliver(queued_message)

      expect(queued_message.reload.status).to eq("canceled")
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "sem nada novo, a mensagem sai" do
      deliver(queued_message)
      expect(queued_message.reload.status).to eq("sent")
    end
  end

  it "lead excluído depois de enfileirar: a mensagem do passo é cancelada" do
    campaign = build_campaign(org, cadence: build_cadence(org, steps: [ email_step, email_step(wait_days: 2) ]))
    run_enrollment(org, enroll(org, campaign, lead).first)
    message = queued_message
    within_tenant(org) { lead.destroy! }

    deliver(message)
    expect(message.reload).to have_attributes(status: "canceled", error_code: "enrollment_stopped")
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "campanha pausada segura a mensagem na fila; retomada, ela sai" do
    campaign = build_campaign(org, cadence: build_cadence(org, steps: [ email_step, email_step(wait_days: 2) ]))
    run_enrollment(org, enroll(org, campaign, lead).first)
    message = queued_message
    within_tenant(org) { Campaigns::ChangeStatus.call(campaign: campaign, status: "paused") }

    freeze_time do
      deliver(message)
      expect(message.reload).to have_attributes(status: "queued", attempts: 0)
      expect(message.next_attempt_at).to eq(described_class::PAUSED_RECHECK.from_now)
    end
    expect(ActionMailer::Base.deliveries).to be_empty

    within_tenant(org) { Campaigns::ChangeStatus.call(campaign: campaign.reload, status: "running") }
    travel(described_class::PAUSED_RECHECK + 1.minute) { deliver(message) }
    expect(message.reload.status).to eq("sent")
  end
end
