require "rails_helper"

RSpec.describe IdentityMailer do
  it "envia link de redefinição com token que identifica o usuário" do
    user = create(:user)
    mail = described_class.password_reset(user)
    token = CGI.unescape(mail.text_part.body.to_s[/token=(\S+)/, 1])
    expect(mail.to).to eq([ user.email ])
    expect(User.find_by_password_reset_token(token)).to eq(user)
  end
end
