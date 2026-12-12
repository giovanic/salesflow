require "rails_helper"

RSpec.describe PrivacyIncident do
  let(:org) { create_organization }

  around { |example| within_tenant(org) { example.run } }

  it "conta 3 dias úteis a partir do dia local da detecção" do
    travel_to Time.utc(2026, 12, 14, 12) do
      incident = create(:privacy_incident, detected_at: Time.utc(2026, 12, 12, 2)) # sexta, 23h em São Paulo
      expect(incident.notification_due_on).to eq(Date.new(2026, 12, 16))
    end
  end

  it "soma dias úteis pulando o fim de semana" do
    expect(Privacy::BusinessDays.add(Date.new(2026, 12, 12), 3)).to eq(Date.new(2026, 12, 16)) # sábado
    expect(Privacy::BusinessDays.add(Date.new(2026, 12, 14), 3)).to eq(Date.new(2026, 12, 17)) # segunda
  end

  it "só o risco relevante tem comunicação pendente, até ANPD e titulares serem avisados" do
    expect(build(:privacy_incident)).not_to be_notification_pending
    incident = build(:privacy_incident, risk_level: "relevant", anpd_notified_at: Time.current)
    expect(incident).to be_notification_pending
    incident.subjects_notified_at = Time.current
    expect(incident).not_to be_notification_pending
  end

  it "grava a data ao encerrar e a limpa ao reabrir" do
    incident = create(:privacy_incident, status: "closed")
    expect(incident.closed_at).to be_present
    incident.update!(status: "open")
    expect(incident.closed_at).to be_nil
  end

  it "recusa categoria desconhecida e data futura" do
    expect(build(:privacy_incident, data_categories: %w[contact nada])).not_to be_valid
    expect(build(:privacy_incident, detected_at: 1.day.from_now)).not_to be_valid
  end
end
