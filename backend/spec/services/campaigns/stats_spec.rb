require "rails_helper"

RSpec.describe Campaigns::Stats do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let!(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:cadence) { build_cadence(org, steps: [ email_step, email_step(wait_days: 2) ]) }
  let(:campaign) { build_campaign(org, cadence: cadence) }

  before { add_member(org, user: sdr) }

  def lead_for(email) = within_tenant(org) { create(:lead, contact: create(:contact, email: email), owner: sdr) }

  it "resume inscrições, mensagens por canal, respostas, reuniões e descadastros" do
    leads = %w[a@x.com b@x.com c@x.com].map { |email| lead_for(email) }
    enrollments = enroll(org, campaign, *leads)
    perform_enqueued_jobs(only: DeliverMessageJob) { enrollments.each { |enrollment| run_enrollment(org, enrollment) } }

    within_tenant(org) do
      Messaging::RecordInbound.call(account: account, channel: "email", from_address: "a@x.com", body: "Sim",
        external_id: "<r1@x>", received_at: Time.current)
      create(:meeting, lead: leads[0], assigned_to: sdr, booked_by: sdr)
      Privacy::Suppress.call(channel: "email", address: "b@x.com", reason: "unsubscribed")
    end

    stats = within_tenant(org) { described_class.call(campaign.reload) }

    expect(stats).to include(enrolled: 3, contacted: 3, replied: 1, reply_rate: 33.3, meetings_booked: 1, opted_out: 1,
      converted: 0)
    expect(stats[:by_status]).to eq("active" => 1, "stopped" => 2)
    expect(stats[:stop_reasons]).to eq("replied" => 1, "opted_out" => 1)
    expect(stats[:messages][:email]).to include(sent: 3, delivered: 0, failed: 0, bounced: 0)
  end

  def reply_from(email, at: Time.current)
    within_tenant(org) do
      Messaging::RecordInbound.call(account: account, channel: "email", from_address: email, body: "Oi",
        external_id: "<#{SecureRandom.hex(4)}@x>", received_at: at)
    end
  end

  it "só conta resposta de quem foi contatado: a taxa nunca passa de 100%" do
    contacted_lead, waiting_lead = %w[a@x.com b@x.com].map { |email| lead_for(email) }
    enrollments = enroll(org, campaign, contacted_lead, waiting_lead)
    perform_enqueued_jobs(only: DeliverMessageJob) { run_enrollment(org, enrollments.first) }

    reply_from("a@x.com")
    reply_from("b@x.com") # ainda não recebeu nada da campanha

    stats = within_tenant(org) { described_class.call(campaign.reload) }
    expect(stats).to include(contacted: 1, replied: 1, reply_rate: 100.0)
    expect(within_tenant(org) { described_class.summaries([ campaign.id ]) }[campaign.id]).to include(contacted: 1, replied: 1, reply_rate: 100.0)
  end

  it "resposta muito depois de a cadência terminar não conta para a campanha" do
    lead = lead_for("a@x.com")
    enrollment = enroll(org, campaign, lead).first
    perform_enqueued_jobs(only: DeliverMessageJob) { run_enrollment(org, enrollment) }
    within_tenant(org) { enrollment.reload.update!(status: "completed", completed_at: Time.current, next_run_at: nil) }

    reply_from("a@x.com", at: 60.days.from_now)

    expect(within_tenant(org) { described_class.call(campaign.reload) }).to include(contacted: 1, replied: 0)
  end

  it "campanha vazia não divide por zero" do
    expect(within_tenant(org) { described_class.call(campaign) }).to include(enrolled: 0, reply_rate: nil)
  end
end
