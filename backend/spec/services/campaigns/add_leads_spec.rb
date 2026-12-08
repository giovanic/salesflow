require "rails_helper"

RSpec.describe Campaigns::AddLeads do
  let!(:org) { create_organization }
  let!(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:cadence) { build_cadence(org, steps: [ email_step ]) }
  let(:campaign) { build_campaign(org, cadence: cadence) }

  def lead_for(email, **attributes)
    within_tenant(org) { create(:lead, contact: create(:contact, email: email), **attributes) }
  end

  def add(leads, dry_run: true, target: campaign)
    within_tenant(org) do
      described_class.call(campaign: target, lead_ids: leads.map(&:id), scope: Lead.all, dry_run: dry_run)
    end
  end

  it "na prévia conta quem entra e agrupa quem fica de fora, sem gravar" do
    ok = lead_for("a@x.com")
    busy = lead_for("b@x.com")
    other = build_campaign(org, cadence: cadence)
    enroll(org, other, busy)
    closed = lead_for("c@x.com", pipeline_stage: within_tenant(org) { PipelineStage.find_by!(kind: "lost") }, lost_reason: "Sem verba")

    result = add([ ok, busy, closed ])

    expect(result).to eq(added: 1, skipped: { "already_enrolled" => [ busy.id ], "lead_closed" => [ closed.id ] })
    expect(within_tenant(org) { campaign.enrollments.count }).to eq(0)
  end

  it "inscreve, registra no histórico e começa a cadência na hora" do
    lead = lead_for("a@x.com")
    perform_enqueued_jobs(only: [ RunEnrollmentJob, DeliverMessageJob ]) { add([ lead ], dry_run: false) }

    within_tenant(org) do
      # Cadência de um passo: executou na hora e concluiu.
      expect(campaign.enrollments.sole).to have_attributes(status: "completed", lead_id: lead.id, contact_id: lead.contact_id)
      expect(lead.history_events.where(action: "cadence_enrolled").count).to eq(1)
    end
    expect(ActionMailer::Base.deliveries.map(&:to)).to eq([ [ "a@x.com" ] ])
  end

  it "campanha em rascunho inscreve sem executar" do
    draft = build_campaign(org, cadence: cadence, status: "draft")
    add([ lead_for("a@x.com") ], dry_run: false, target: draft)
    expect(within_tenant(org) { draft.enrollments.sole.next_run_at }).to be_nil
  end

  it "descadastrado fica de fora, mesmo reimportado (teste crítico 3)" do
    first = lead_for("ana@x.com")
    within_tenant(org) do
      Privacy::Suppress.call(channel: "email", address: "ana@x.com", reason: "unsubscribed")
      contact = first.contact
      first.destroy!
      contact.destroy!
    end
    again = lead_for("ana@x.com")

    expect(add([ again ])).to eq(added: 0, skipped: { "not_eligible" => [ again.id ] })
  end

  it "cadência que começa por ligação deixa de fora quem pediu para não ligar" do
    call_campaign = build_campaign(org, cadence: build_cadence(org, steps: [ { kind: "call", wait_minutes: 0 } ]))
    blocked = within_tenant(org) { create(:lead, contact: create(:contact, email: "a@x.com", phone: "(11) 98888-7777")) }
    ok = within_tenant(org) { create(:lead, contact: create(:contact, email: "b@x.com", phone: "(11) 97777-6666")) }
    within_tenant(org) { Privacy::Suppress.call(channel: "phone", address: "+55 11 988887777", reason: "unsubscribed") }

    expect(add([ blocked, ok ], target: call_campaign)).to eq(added: 1, skipped: { "not_eligible" => [ blocked.id ] })
  end

  it "não aceita mais de 500 leads" do
    expect do
      within_tenant(org) do
        described_class.call(campaign: campaign, lead_ids: Array.new(501) { SecureRandom.uuid }, scope: Lead.all, dry_run: true)
      end
    end.to raise_error(ApplicationError::BusinessRule, /500/)
  end

  it "lead fora do alcance de quem pede cancela o lote" do
    lead = lead_for("a@x.com")
    expect do
      within_tenant(org) { described_class.call(campaign: campaign, lead_ids: [ lead.id ], scope: Lead.none, dry_run: true) }
    end.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "não inscreve em campanha encerrada" do
    within_tenant(org) { Campaigns::ChangeStatus.call(campaign: campaign, status: "finished") }
    expect { add([ lead_for("a@x.com") ]) }.to raise_error(ApplicationError::BusinessRule)
  end
end
