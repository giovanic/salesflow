require "rails_helper"

RSpec.describe Ai::Settings do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  around do |example|
    within_tenant(org) { Current.set(organization: org, user: owner) { example.run } }
  end

  subject(:settings) { described_class.new(org) }

  it "nasce desligada e com os limites padrão" do
    expect(settings).not_to be_enabled
    expect(settings.monthly_credit_limit).to eq(3000)
    expect(settings.user_daily_limit).to eq(100)
  end

  it "ligar exige o aceite do aviso" do
    expect { settings.update!({ enabled: true }, actor: owner) }
      .to raise_error(ApplicationError::BusinessRule) { |error| expect(error.code).to eq("terms_required") }
    expect(described_class.new(org.reload)).not_to be_enabled
  end

  it "liga com aceite, guarda quem ligou e audita" do
    settings.update!({ enabled: true, accept_terms: true }, actor: owner)

    reloaded = described_class.new(org.reload)
    expect(reloaded).to be_enabled
    expect(reloaded.to_h).to include(enabled_by_id: owner.id)
    expect(AuditLog.where(action: "ai.enabled").count).to eq(1)
  end

  it "desligar e mudar limites também vão para a auditoria" do
    settings.update!({ enabled: true, accept_terms: true }, actor: owner)
    described_class.new(org.reload).update!({ enabled: false, monthly_credit_limit: 500 }, actor: owner)

    expect(AuditLog.pluck(:action)).to include("ai.disabled", "ai.limits_changed")
    expect(AuditLog.find_by(action: "ai.limits_changed").changeset).to include("monthly_credit_limit" => [ 3000, 500 ])
  end

  it "o limite mensal fica entre 1 e o teto da plataforma" do
    expect { settings.update!({ monthly_credit_limit: 20_000 }, actor: owner) }.to raise_error(ActiveRecord::RecordInvalid)
    expect { settings.update!({ user_daily_limit: 0 }, actor: owner) }.to raise_error(ActiveRecord::RecordInvalid)
  end
end
