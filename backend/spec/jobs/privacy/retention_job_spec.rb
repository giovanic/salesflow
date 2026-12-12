require "rails_helper"

RSpec.describe Privacy::RetentionScheduleJob do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let!(:suspended) { create_organization.tap { |organization| organization.update!(status: "suspended") } }

  it "apaga sessões vencidas há mais de 30 dias e roda a retenção de cada organização ativa" do
    old = owner.sessions.create!(expires_at: 31.days.ago)
    recent = owner.sessions.create!(expires_at: 29.days.ago)

    perform_enqueued_jobs { described_class.perform_now }

    expect(Session.where(id: [ old.id, recent.id ]).ids).to eq([ recent.id ])
    logs = AuditLog.where(action: "privacy.retention_run")
    expect(logs.pluck(:organization_id)).to eq([ org.id ])
    expect(logs.sole.metadata).to include("webhook_payloads" => 0, "inactive_contacts" => 0)
  end

  it "está na agenda diária" do
    schedule = YAML.load_file(Rails.root.join("config/schedule.yml"))
    expect(schedule["privacy_retention"]).to include("cron" => "0 3 * * *", "class" => described_class.name)
  end
end
