require "rails_helper"

RSpec.describe Messaging::BounceParser do
  def bounce(status)
    raw = Rails.root.join("spec/fixtures/emails/bounce_permanent.eml").read
      .gsub("{{STATUS}}", status).gsub("{{ORIGINAL_ID}}", "<orig-1@empresa.com.br>")
    Mail.new(raw)
  end

  it "reconhece bounce permanente (5.x.x) com o Message-ID original" do
    expect(described_class.parse(bounce("5.1.1")))
      .to eq(permanent: true, status: "5.1.1", original_message_id: "<orig-1@empresa.com.br>")
  end

  it "reconhece falha temporária (4.x.x)" do
    expect(described_class.parse(bounce("4.2.2"))).to include(permanent: false, status: "4.2.2")
  end

  it "devolve nil para e-mail comum" do
    raw = Rails.root.join("spec/fixtures/emails/reply.eml").read.gsub("{{IN_REPLY_TO}}", "<x@y>")
    expect(described_class.parse(Mail.new(raw))).to be_nil
  end
end
