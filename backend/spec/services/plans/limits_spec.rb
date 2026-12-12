require "rails_helper"

RSpec.describe Plans::Limits do
  let(:organization) { create_organization }

  def plan_with(**limits)
    stub_const("Plan::CATALOG", Plan::CATALOG.merge("pilot" => Plan.fetch("pilot").with(**limits)))
  end

  it "o catálogo e a restrição do banco têm os mesmos planos" do
    Plan.keys.each { |key| expect { organization.update!(plan: key) }.not_to raise_error }
    expect { organization.update_columns(plan: "outro") }.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "conta os leads uma vez por requisição e confere de novo antes de recusar" do
    plan_with(leads: 3)
    within_tenant(organization) do
      limits = described_class.current
      3.times { limits.check_lead! } # contou três, mas nenhum foi gravado
      expect { limits.check_lead! }.not_to raise_error
      create_list(:lead, 3)
      Current.leads_count = nil
      expect { described_class.current.check_lead! }.to raise_error(ApplicationError::BusinessRule, /até 3 leads/)
    end
  end

  it "sem limite no plano, não conta nada" do
    organization.update!(plan: "enterprise")
    within_tenant(organization) do
      expect(Lead).not_to receive(:count)
      described_class.current.check_lead!
      expect(described_class.current).not_to be_messages_exhausted
    end
  end

  it "com as mensagens do mês esgotadas, a cadência espera um dia e depois segue" do
    within_tenant(organization) { create(:channel_account, default: true) }
    cadence = build_cadence(organization, steps: [ email_step ])
    campaign = build_campaign(organization, cadence: cadence)
    lead = within_tenant(organization) { create(:lead, contact: create(:contact, email: "a@x.com")) }
    enrollment = enroll(organization, campaign, lead).first
    now = 1.minute.from_now.change(usec: 0)

    plan_with(messages: 0)
    run_enrollment(organization, enrollment, now: now)
    within_tenant(organization) do
      expect(enrollment.reload).to have_attributes(status: "active", current_position: 0, next_run_at: now + 1.day)
      expect(Message.count).to eq(0)
    end

    plan_with(messages: 1)
    run_enrollment(organization, enrollment, now: now + 1.day)
    within_tenant(organization) do
      expect(Message.count).to eq(1)
      expect(described_class.current).to be_messages_exhausted
    end
  end

  it "trocar de plano fica na auditoria" do
    Plans::Change.call(organization: organization, plan: "growth")
    expect(organization.reload.plan).to eq("growth")
    log = AuditLog.find_by!(action: "organization.plan_changed")
    expect(log).to have_attributes(organization_id: organization.id, changeset: { "plan" => %w[pilot growth] })
  end
end
