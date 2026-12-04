require "rails_helper"

RSpec.describe AuditLog do
  it "é imutável" do
    log = described_class.record!("teste", organization: nil)
    expect { log.update!(action: "outra") }.to raise_error(ActiveRecord::ReadOnlyRecord)
    expect(log.destroy).to be(false)
  end
end
