require "rails_helper"

RSpec.describe PrivacyRequest do
  let(:org) { create_organization }

  def build_request(**attrs) = build(:privacy_request, **attrs)

  it "calcula o prazo em 15 dias a partir do recebimento no fuso da organização" do
    within_tenant(org) do
      request = create(:privacy_request, received_at: Time.utc(2026, 12, 10, 12))
      expect(request.due_on).to eq(Date.new(2026, 12, 25))
    end
  end

  it "usa o dia local da organização (23h em São Paulo ainda é o mesmo dia)" do
    within_tenant(org) do
      request = create(:privacy_request, received_at: Time.utc(2026, 12, 11, 1)) # 22h do dia 10 em SP
      expect(request.due_on).to eq(Date.new(2026, 12, 25))
    end
  end

  it "exige e-mail ou telefone" do
    within_tenant(org) do
      request = build_request(subject_email: nil, subject_phone: nil)
      expect(request).not_to be_valid
      expect(request.errors[:base]).to be_present
      expect(build_request(subject_email: nil, subject_phone: "+5511988887777")).to be_valid
    end
  end

  it "exige o motivo quando rejeitada" do
    within_tenant(org) do
      expect(build_request(status: "rejected")).not_to be_valid
      expect(build_request(status: "rejected", rejection_reason: "Identidade não confirmada")).to be_valid
    end
  end

  describe "escopos" do
    it "pending e overdue" do
      within_tenant(org) do
        late = create(:privacy_request, received_at: 20.days.ago)
        fresh = create(:privacy_request)
        done = create(:privacy_request, received_at: 30.days.ago, status: "completed")

        expect(described_class.pending).to contain_exactly(late, fresh)
        expect(described_class.overdue).to contain_exactly(late)
        expect(done).not_to be_overdue
        expect(late).to be_overdue
      end
    end
  end

  it "report_available? exige anexo e validade futura" do
    within_tenant(org) do
      request = create(:privacy_request)
      expect(request.report_available?).to be(false)
      request.report_html.attach(io: StringIO.new("<p>x</p>"), filename: "r.html", content_type: "text/html")
      request.update!(report_expires_at: 1.day.from_now)
      expect(request.report_available?).to be(true)
      request.update!(report_expires_at: 1.minute.ago)
      expect(request.report_available?).to be(false)
    end
  end
end
