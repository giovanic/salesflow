require "rails_helper"

RSpec.describe Webhooks::WhatsappProcess do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, :whatsapp_sandbox, default: true) } }
  let(:contact) { within_tenant(org) { create(:contact, phone: "(11) 98888-7777") } }

  def ingest(payload)
    body = JSON.generate(payload)
    within_tenant(org) { Webhooks::WhatsappIngest.call(account: account, raw_body: body, signature: nil, verify: false) }
  end

  def process_all
    within_tenant(org) { WebhookEvent.where(status: "pending").find_each { |event| described_class.call(event: event) } }
  end

  def outbound
    within_tenant(org) do
      Privacy::RecordConsent.call(contact: contact, channel: "whatsapp", status: "opted_in", source: "Site")
      message = Messaging::Enqueue.call(contact: contact, lead: nil, channel: "whatsapp", account: account, body: "Olá",
        template: { name: "primeiro_contato", language: "pt_BR", params: [ "Ana" ] }, idempotency_key: SecureRandom.hex)
      message.update!(status: "sent", provider_message_id: "wamid.out1")
      message
    end
  end

  it "atualiza a entrega e a leitura pelo id do provedor" do
    message = outbound
    ingest(whatsapp_payload(statuses: [ whatsapp_status("wamid.out1", "delivered") ]))
    process_all
    expect(message.reload).to have_attributes(status: "delivered")
    expect(message.delivered_at).to be_present
  end

  it "leitura antes da entrega não é rebaixada pelo evento atrasado" do
    message = outbound
    ingest(whatsapp_payload(statuses: [ whatsapp_status("wamid.out1", "read") ]))
    process_all
    ingest(whatsapp_payload(statuses: [ whatsapp_status("wamid.out1", "delivered") ]))
    process_all
    expect(message.reload.status).to eq("read")
    expect(message.delivered_at).to be_present
  end

  it "falha informada pelo provedor marca a mensagem como falha com o código" do
    message = outbound
    ingest(whatsapp_payload(statuses: [
      whatsapp_status("wamid.out1", "failed", errors: [ { "code" => 131_026, "title" => "Message undeliverable" } ])
    ]))
    process_all
    expect(message.reload).to have_attributes(status: "failed", error_code: "131026", error_message: "Message undeliverable")
  end

  it "status de mensagem desconhecida fica ignorado" do
    ingest(whatsapp_payload(statuses: [ whatsapp_status("wamid.outra", "delivered") ]))
    process_all
    expect(within_tenant(org) { WebhookEvent.last.status }).to eq("ignored")
  end

  it "\"Sair\" descadastra o número e enfileira a confirmação" do
    contact
    ingest(whatsapp_payload(messages: [ whatsapp_text("wamid.in9", " Sair ") ]))
    process_all

    within_tenant(org) do
      expect(Suppression.find_by!(channel: "whatsapp", address: "+5511988887777").reason).to eq("whatsapp_opt_out")
      ack = Message.outbound.last
      expect(ack).to have_attributes(body: Webhooks::WhatsappProcess::OPT_OUT_REPLY, compliance_notice: true)
    end
  end

  it "\"SAIR\" de número sem o nono dígito bloqueia o telefone cadastrado do contato" do
    contact
    ingest(whatsapp_payload(messages: [ whatsapp_text("wamid.in10", "SAIR", from: "551188887777") ]))
    process_all

    within_tenant(org) do
      expect(Privacy::Eligibility.check(contact: contact, channel: "whatsapp").ok).to be(false)
      expect(Suppression.where(channel: "whatsapp").pluck(:address)).to include("+5511988887777")
    end
  end

  it "a confirmação do descadastro é entregue apesar da supressão" do
    contact
    ingest(whatsapp_payload(messages: [ whatsapp_text("wamid.in9", "PARAR") ]))
    perform_enqueued_jobs(only: DeliverMessageJob) { process_all }
    expect(within_tenant(org) { Message.outbound.last.status }).to eq("sent")
  end

  it "texto qualquer não descadastra" do
    contact
    ingest(whatsapp_payload(messages: [ whatsapp_text("wamid.in8", "Pode sair amanhã?") ]))
    process_all
    expect(within_tenant(org) { Suppression.count }).to eq(0)
  end

  it "erro no processamento volta para a fila e desiste depois de 5 tentativas" do
    ingest(whatsapp_payload(messages: [ whatsapp_text("wamid.in7", "Oi") ]))
    allow(Messaging::RecordInbound).to receive(:call).and_raise(StandardError, "falhou")
    event = within_tenant(org) { WebhookEvent.last }

    5.times { within_tenant(org) { described_class.call(event: event.reload) } }

    expect(event.reload).to have_attributes(status: "failed", attempts: 5, error_message: "falhou")
  end
end
