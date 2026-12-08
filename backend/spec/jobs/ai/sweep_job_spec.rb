require "rails_helper"

RSpec.describe Ai::SweepJob do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }

  before { add_member(org, user: sdr, role: "sdr") }

  it "marca como timeout os pedidos abertos há mais de 5 minutos e libera a reserva" do
    stuck, fresh = within_tenant(org) do
      [ create(:ai_request, user: sdr, status: "running", reserved_micros: 9_000, result: nil, created_at: 6.minutes.ago),
        create(:ai_request, user: sdr, status: "pending", reserved_micros: 9_000, result: nil, created_at: 1.minute.ago) ]
    end

    described_class.perform_now

    expect(stuck.reload).to have_attributes(status: "failed", error_code: "timeout", reserved_micros: 0)
    expect(fresh.reload).to have_attributes(status: "pending", reserved_micros: 9_000)
  end
end
