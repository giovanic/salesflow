require "rails_helper"

RSpec.describe Messaging::RecordInbound do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:whatsapp) { within_tenant(org) { create(:channel_account, :whatsapp_sandbox, default: true) } }
  let(:contact) { within_tenant(org) { create(:contact, email: "ana@cliente.com.br", phone: "(11) 98888-7777") } }
  let!(:lead) { within_tenant(org) { create(:lead, contact: contact) } }

  def record(**attributes)
    within_tenant(org) do
      described_class.call(account: account, channel: "email", from_address: "Ana@Cliente.com.br",
        body: "Tenho interesse", subject: "Re: Proposta", external_id: "<r1@cliente.com.br>",
        email_message_id: "<r1@cliente.com.br>", received_at: Time.current, **attributes)
    end
  end

  it "grava a resposta, abre a conversa e atualiza a última atividade do lead" do
    message = record

    expect(message).to have_attributes(direction: "inbound", status: "received", contact_id: contact.id,
      lead_id: lead.id, body: "Tenho interesse")
    conversation = message.conversation
    expect(conversation).to have_attributes(status: "open", unread_count: 1)
    expect(conversation.last_inbound_at).to be_present
    expect(lead.reload.last_activity_at).to be_present
  end

  it "o mesmo e-mail lido duas vezes vira uma mensagem só (teste crítico 5)" do
    first = record
    second = record
    expect(second).to eq(first)
    expect(within_tenant(org) { Message.count }).to eq(1)
    expect(first.conversation.reload.unread_count).to eq(1)
  end

  it "casa a resposta pela thread mesmo vindo de outro endereço" do
    sent = within_tenant(org) do
      Messaging::Enqueue.call(contact: contact, lead: lead, channel: "email", account: account, subject: "Proposta",
        body: "Oi", idempotency_key: "k")
    end
    message = record(from_address: "assistente@cliente.com.br", in_reply_to: sent.email_message_id)
    expect(message.conversation).to eq(sent.conversation)
  end

  it "ignora quem não é contato da organização" do
    expect(record(from_address: "desconhecido@x.com")).to be_nil
  end

  it "casa o WhatsApp pelo telefone em qualquer formato" do
    message = within_tenant(org) do
      described_class.call(account: whatsapp, channel: "whatsapp", from_address: "5511988887777", body: "Oi",
        external_id: "wamid.1", received_at: Time.current)
    end
    expect(message.contact).to eq(contact)
    expect(message.conversation.channel).to eq("whatsapp")
  end

  it "casa o celular brasileiro que a Meta manda sem o nono dígito" do
    message = within_tenant(org) do
      described_class.call(account: whatsapp, channel: "whatsapp", from_address: "551188887777", body: "Oi",
        external_id: "wamid.sem9", received_at: Time.current)
    end
    expect(message.contact).to eq(contact)
  end
end
