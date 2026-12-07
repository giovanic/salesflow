require "rails_helper"

RSpec.describe Meeting do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let(:executive) { create(:user) }

  around { |example| within_tenant(org) { example.run } }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: executive, role: "account_executive")
  end

  def meeting(**attributes)
    within_tenant(org) do
      lead = attributes.delete(:lead) || create(:lead, owner: sdr)
      build(:meeting, lead: lead, booked_by: sdr, assigned_to: executive, **attributes)
    end
  end

  it "só uma reunião agendada por lead" do
    first = meeting.tap(&:save!)
    second = meeting(lead: first.lead)
    expect(second).not_to be_valid
    expect(second.errors[:lead]).to be_present

    within_tenant(org) { first.update!(status: "canceled", canceled_reason: "Lead pediu") }
    expect(meeting(lead: first.lead)).to be_valid
  end

  it "executivo precisa ser membro ativo" do
    membership_of(executive, org).update!(status: "suspended")
    expect(meeting).not_to be_valid
  end

  it "duração entre 5 e 480 minutos" do
    expect(meeting(duration_minutes: 4)).not_to be_valid
    expect(meeting(duration_minutes: 481)).not_to be_valid
    expect(meeting(duration_minutes: 480)).to be_valid
  end

  it "cancelar exige motivo" do
    record = meeting.tap(&:save!)
    within_tenant(org) do
      record.status = "canceled"
      expect(record).not_to be_valid
      expect(record.errors[:canceled_reason]).to be_present
    end
  end

  it "realizada ou não compareceu só depois do início" do
    record = meeting(scheduled_at: 1.hour.from_now).tap(&:save!)
    within_tenant(org) do
      record.status = "held"
      expect(record).not_to be_valid
      travel_to(2.hours.from_now) { expect(record).to be_valid }
    end
  end

  it "reunião concluída não volta a agendada" do
    record = meeting(scheduled_at: 1.hour.ago).tap(&:save!)
    within_tenant(org) do
      record.update!(status: "held")
      record.status = "scheduled"
      expect(record).not_to be_valid
    end
  end
end
