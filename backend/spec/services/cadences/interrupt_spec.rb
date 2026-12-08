require "rails_helper"

RSpec.describe Cadences::Interrupt do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let!(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:contact) { within_tenant(org) { create(:contact, email: "ana@cliente.com.br") } }
  let(:lead) { within_tenant(org) { create(:lead, contact: contact, owner: sdr) } }
  let(:cadence) { build_cadence(org, steps: [ email_step, email_step(wait_days: 2, subject: "De novo") ]) }
  let(:campaign) { build_campaign(org, cadence: cadence) }
  let(:enrollment) { enroll(org, campaign, lead).first }

  before { add_member(org, user: sdr) }

  def reply_from_contact
    within_tenant(org) do
      Messaging::RecordInbound.call(account: account, channel: "email", from_address: "ana@cliente.com.br",
        body: "Tenho interesse", external_id: "<r#{SecureRandom.hex}@x>", received_at: Time.current)
    end
  end

  it "resposta interrompe a sequência e o passo seguinte não sai (teste crítico 4)" do
    run_enrollment(org, enrollment)
    reply_from_contact

    expect(enrollment.reload).to have_attributes(status: "stopped", stop_reason: "replied", next_run_at: nil)
    travel 3.days do
      within_tenant(org) { Cadences::Tick.call }
      perform_enqueued_jobs(only: RunEnrollmentJob)
    end
    expect(within_tenant(org) { CadenceStepRun.count }).to eq(1)
    event = within_tenant(org) { lead.history_events.find_by!(action: "cadence_stopped") }
    expect(event.metadata).to include("reason" => "replied", "campaign_id" => campaign.id)
  end

  it "resposta entre enfileirar e entregar cancela a mensagem" do
    run_enrollment(org, enrollment)
    message = within_tenant(org) { Message.outbound.sole }
    reply_from_contact

    within_tenant(org) { Messaging::Deliver.call(message: message.reload) }

    expect(message.reload).to have_attributes(status: "canceled", error_code: "enrollment_stopped")
    expect(ActionMailer::Base.deliveries).to be_empty
    expect(within_tenant(org) { CadenceStepRun.sole.status }).to eq("skipped")
  end

  it "reunião agendada interrompe quando a cadência pede" do
    enrollment
    within_tenant(org) { create(:meeting, lead: lead, assigned_to: sdr, booked_by: sdr) }
    expect(enrollment.reload).to have_attributes(status: "stopped", stop_reason: "meeting_booked")
  end

  it "reunião não interrompe quando a cadência não pede" do
    within_tenant(org) { cadence.update!(stop_on_meeting: false) }
    enrollment
    within_tenant(org) { create(:meeting, lead: lead, assigned_to: sdr, booked_by: sdr) }
    expect(enrollment.reload.status).to eq("active")
  end

  it "lead ganho ou perdido interrompe" do
    enrollment
    won = within_tenant(org) { PipelineStage.find_by!(kind: "won") }
    within_tenant(org) { lead.update!(pipeline_stage: won) }
    expect(enrollment.reload).to have_attributes(status: "stopped", stop_reason: "lead_closed")
  end

  it "falha permanente marca o passo e a cadência segue (teste crítico 6)" do
    adapter = instance_double(Channels::Sandbox)
    allow(adapter).to receive(:deliver).and_raise(Channels::Errors::Permanent.new("Caixa inexistente", code: "550"))
    allow_any_instance_of(ChannelAccount).to receive(:adapter).and_return(adapter)

    perform_enqueued_jobs(only: DeliverMessageJob) { run_enrollment(org, enrollment) }

    expect(within_tenant(org) { CadenceStepRun.sole }).to have_attributes(status: "failed", skip_reason: "550")
    expect(enrollment.reload).to have_attributes(status: "active", current_position: 1)
    expect(enrollment.next_run_at).to be > Time.current
  end

  it "não mexe em inscrição já concluída" do
    enrollment.update_columns(status: "completed")
    within_tenant(org) { described_class.for_lead(lead, reason: "manual") }
    expect(enrollment.reload.status).to eq("completed")
  end
end
