# Montagem de cadências, campanhas e inscrições pelos próprios serviços.
module CadenceHelpers
  ALWAYS_OPEN = { send_days: (0..6).to_a, send_start_minute: 0, send_end_minute: 1440 }.freeze

  def email_step(wait_days: 0, subject: "Ideia para {{empresa.nome|você}}", body: "Oi {{contato.primeiro_nome}}", **extra)
    { kind: "email", wait_minutes: wait_days * 1440, subject: subject, body: body, **extra }
  end

  def build_cadence(org, steps:, **attributes)
    within_tenant(org) do
      Cadences::Save.call(cadence: Cadence.new, attributes: { name: "Outbound", status: "active", **ALWAYS_OPEN,
        steps: steps, **attributes })
    end
  end

  def build_campaign(org, cadence:, status: "running")
    within_tenant(org) do
      campaign = Campaign.create!(name: "Campanha #{SecureRandom.hex(2)}", cadence: cadence)
      Campaigns::ChangeStatus.call(campaign: campaign, status: "running") if status == "running"
      campaign.reload
    end
  end

  def enroll(org, campaign, *leads)
    within_tenant(org) do
      Campaigns::AddLeads.call(campaign: campaign, lead_ids: leads.map(&:id), scope: Lead.all, dry_run: false)
      CadenceEnrollment.where(lead_id: leads.map(&:id), campaign_id: campaign.id).order(:created_at).to_a
    end
  end

  def run_enrollment(org, enrollment, now: Time.current)
    within_tenant(org) { Cadences::RunEnrollment.call(enrollment: CadenceEnrollment.find(enrollment.id), now: now) }
  end
end

RSpec.configure { |config| config.include CadenceHelpers }
