# AI Copilot nos specs: ligar a IA sem passar pela tela, montar o contexto de autorização e criar mensagens recebidas.
module AiHelpers
  def enable_ai(org, **limits)
    data = { "enabled" => true }.merge(limits.transform_keys(&:to_s))
    org.update!(settings: (org.settings || {}).merge("ai" => data))
  end

  def auth_context(user, org) = AuthorizationContext.new(user: user, membership: membership_of(user, org))

  def ai_inbound(org, lead, body:, at: Time.current)
    within_tenant(org) do
      account = ChannelAccount.find_by(channel: "email") || create(:channel_account)
      message_id = "<#{SecureRandom.hex(6)}@cliente>"
      Messaging::RecordInbound.call(account: account, channel: "email", from_address: lead.contact.email, body: body,
        subject: "Re: Ideia", external_id: message_id, email_message_id: message_id, received_at: at)
    end
  end
end

RSpec.configure { |config| config.include AiHelpers }
