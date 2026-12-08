require "rails_helper"

RSpec.describe Messaging::ImapFetch do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, :smtp_imap, default: true, imap_last_uid: 10) } }
  let(:contact) { within_tenant(org) { create(:contact, email: "ana@cliente.com.br") } }
  let!(:lead) { within_tenant(org) { create(:lead, contact: contact) } }
  let(:sent) do
    within_tenant(org) do
      Messaging::Enqueue.call(contact: contact, lead: lead, channel: "email", account: account, subject: "Proposta",
        body: "Olá", idempotency_key: "k").tap { |message| message.update!(status: "sent") }
    end
  end
  let(:adapter) { instance_double(Channels::SmtpImap) }

  before { allow_any_instance_of(ChannelAccount).to receive(:adapter).and_return(adapter) }

  def eml(name, **values)
    raw = Rails.root.join("spec/fixtures/emails/#{name}.eml").read
    values.each { |key, value| raw = raw.gsub("{{#{key.to_s.upcase}}}", value) }
    raw
  end

  def fetch = within_tenant(org) { described_class.call(account: account.reload) }

  it "grava a resposta na conversa do e-mail enviado, sem a citação, e avança o ponteiro" do
    allow(adapter).to receive(:fetch_since).with(10, limit: 100).and_return([ [ 11, eml("reply", in_reply_to: sent.email_message_id) ] ])

    fetch

    reply = within_tenant(org) { Message.inbound.last }
    expect(reply.conversation_id).to eq(sent.conversation_id)
    expect(reply.body).to eq("Oi, tenho interesse. Podemos falar amanhã?")
    expect(reply.email_message_id).to eq("<resposta-1@cliente.com.br>")
    expect(account.reload.imap_last_uid).to eq(11)
  end

  it "o mesmo e-mail lido de novo (ponteiro não avançou) não duplica (teste crítico 5)" do
    raw = eml("reply", in_reply_to: sent.email_message_id)
    allow(adapter).to receive(:fetch_since).and_return([ [ 11, raw ] ])
    fetch
    account.update_column(:imap_last_uid, 10)
    fetch
    expect(within_tenant(org) { Message.inbound.count }).to eq(1)
  end

  it "bounce permanente marca a mensagem e descadastra o endereço" do
    allow(adapter).to receive(:fetch_since)
      .and_return([ [ 11, eml("bounce_permanent", status: "5.1.1", original_id: sent.email_message_id) ] ])

    fetch

    expect(sent.reload).to have_attributes(status: "bounced", error_code: "5.1.1")
    expect(within_tenant(org) { Suppression.find_by(channel: "email", address: "ana@cliente.com.br")&.reason }).to eq("bounced")
    expect(within_tenant(org) { Message.inbound.count }).to eq(0)
  end

  it "falha temporária de entrega não descadastra" do
    allow(adapter).to receive(:fetch_since)
      .and_return([ [ 11, eml("bounce_permanent", status: "4.2.2", original_id: sent.email_message_id) ] ])
    fetch
    expect(sent.reload.status).to eq("sent")
    expect(within_tenant(org) { Suppression.count }).to eq(0)
  end

  it "um e-mail que não dá para gravar é pulado (com aviso) e não trava a leitura da caixa" do
    broken = eml("reply", in_reply_to: sent.email_message_id).sub("Oi, tenho interesse", "Oi\u0000 tenho interesse")
      .sub("<resposta-1@cliente.com.br>", "<quebrado@cliente.com.br>")
    good = eml("reply", in_reply_to: sent.email_message_id)
    allow(adapter).to receive(:fetch_since).and_return([ [ 11, broken ], [ 12, good ] ])
    allow(Rails.error).to receive(:report)

    fetch

    expect(account.reload.imap_last_uid).to eq(12)
    expect(within_tenant(org) { Message.inbound.pluck(:email_message_id) }).to eq([ "<resposta-1@cliente.com.br>" ])
    expect(Rails.error).to have_received(:report).once
  end

  it "e-mail de quem não é contato é ignorado, mas o ponteiro avança" do
    raw = eml("reply", in_reply_to: "<x@y>").sub("ana@cliente.com.br", "outro@desconhecido.com")
    allow(adapter).to receive(:fetch_since).and_return([ [ 12, raw ] ])
    fetch
    expect(within_tenant(org) { Message.inbound.count }).to eq(0)
    expect(account.reload.imap_last_uid).to eq(12)
  end

  it "na primeira leitura só marca o ponto de partida" do
    account.update_column(:imap_last_uid, nil)
    allow(adapter).to receive(:latest_uid).and_return(345)
    allow(adapter).to receive(:fetch_since)
    fetch
    expect(adapter).not_to have_received(:fetch_since)
    expect(account.reload.imap_last_uid).to eq(345)
  end

  it "credencial recusada põe a conta em erro" do
    allow(adapter).to receive(:fetch_since).and_raise(Channels::Errors::AuthFailed, "IMAP recusou o login")
    fetch
    expect(account.reload).to have_attributes(status: "error", status_message: "IMAP recusou o login")
  end
end
