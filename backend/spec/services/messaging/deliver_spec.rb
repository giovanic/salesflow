require "rails_helper"

RSpec.describe Messaging::Deliver do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:contact) { within_tenant(org) { create(:contact, name: "Ana Souza", email: "ana@cliente.com.br") } }
  let(:lead) { within_tenant(org) { create(:lead, contact: contact) } }

  def enqueue(key: "k1")
    within_tenant(org) do
      Messaging::Enqueue.call(contact: contact, lead: lead, channel: "email", account: account, subject: "Olá",
        body: "Tudo bem?", idempotency_key: key)
    end
  end

  def deliver(message) = within_tenant(org) { described_class.call(message: Message.find(message.id)) }

  def stub_adapter(&block)
    adapter = instance_double(Channels::Sandbox)
    allow(adapter).to receive(:deliver, &block)
    allow_any_instance_of(ChannelAccount).to receive(:adapter).and_return(adapter)
    adapter
  end

  it "entrega pelo sandbox e guarda o retorno do provedor" do
    message = enqueue
    deliver(message)

    message.reload
    expect(message.status).to eq("sent")
    expect(message.sent_at).to be_present
    expect(message.attempts).to eq(1)
    expect(ActionMailer::Base.deliveries.size).to eq(1)
    expect(ActionMailer::Base.deliveries.last.to).to eq([ "ana@cliente.com.br" ])
  end

  it "a mesma chave de idempotência não cria outra mensagem" do
    expect(enqueue(key: "x")).to eq(enqueue(key: "x"))
  end

  it "entrega uma vez mesmo com dois jobs" do
    adapter = stub_adapter { Channels::Result.new(provider_message_id: "p1") }
    message = enqueue
    deliver(message)
    deliver(message)
    expect(adapter).to have_received(:deliver).once
  end

  it "falha temporária re-tenta com espera crescente e desiste na sexta (teste crítico 6)" do
    stub_adapter { raise Channels::Errors::Transient, "timeout" }
    message = enqueue
    expected = [ 1, 5, 15, 60, 180 ]

    freeze_time do
      expected.each_with_index do |minutes, index|
        within_tenant(org) { Message.where(id: message.id).update_all(next_attempt_at: nil) }
        deliver(message)
        message.reload
        expect(message).to have_attributes(status: "queued", attempts: index + 1, error_message: "timeout")
        expect(message.next_attempt_at).to eq(minutes.minutes.from_now)
      end
      within_tenant(org) { Message.where(id: message.id).update_all(next_attempt_at: nil) }
      deliver(message)
    end

    expect(message.reload).to have_attributes(status: "failed", attempts: 6)
  end

  it "não entrega antes da hora da nova tentativa" do
    adapter = stub_adapter { raise Channels::Errors::Transient, "timeout" }
    message = enqueue
    deliver(message)
    deliver(message)
    expect(adapter).to have_received(:deliver).once
  end

  it "falha permanente não re-tenta" do
    stub_adapter { raise Channels::Errors::Permanent.new("Caixa inexistente", code: "550") }
    message = enqueue
    deliver(message)
    expect(message.reload).to have_attributes(status: "failed", error_code: "550", error_message: "Caixa inexistente",
      next_attempt_at: nil)
  end

  it "credencial recusada põe a conta em erro e segura a mensagem sem contar tentativa" do
    stub_adapter { raise Channels::Errors::AuthFailed, "535 senha" }
    message = enqueue
    deliver(message)

    expect(message.reload).to have_attributes(status: "queued", attempts: 0)
    expect(account.reload).to have_attributes(status: "error", status_message: "535 senha")
  end

  it "não envia por conta em erro" do
    adapter = stub_adapter { Channels::Result.new(provider_message_id: "p1") }
    message = enqueue
    account.update!(status: "error")
    deliver(message)
    expect(adapter).not_to have_received(:deliver)
    expect(message.reload.status).to eq("queued")
  end

  it "cancela quem se descadastrou entre enfileirar e entregar (teste crítico 3)" do
    adapter = stub_adapter { Channels::Result.new(provider_message_id: "p1") }
    message = enqueue
    within_tenant(org) { Privacy::Suppress.call(channel: "email", address: "ana@cliente.com.br", reason: "unsubscribed") }

    deliver(message)

    expect(adapter).not_to have_received(:deliver)
    expect(message.reload).to have_attributes(status: "canceled", error_code: "opted_out")
  end

  it "não enfileira para quem não pode receber" do
    within_tenant(org) { Privacy::Suppress.call(channel: "email", address: "ana@cliente.com.br", reason: "manual") }
    expect { enqueue }.to raise_error(Messaging::NotEligible) { |error| expect(error.reason).to eq("suppressed") }
  end

  it "segura para o dia seguinte quando a caixa atinge o limite diário (no fuso da organização)" do
    account.update!(daily_limit: 1)
    travel_to Time.zone.parse("2026-12-08 22:00 -03:00") do
      deliver(enqueue(key: "a"))
      second = enqueue(key: "b")
      deliver(second)
      expect(second.reload.status).to eq("queued")
      expect(second.next_attempt_at).to eq(Time.zone.parse("2026-12-09 00:00 -03:00"))
    end
  end

  describe "WhatsApp em texto livre" do
    let(:whatsapp) { within_tenant(org) { create(:channel_account, :whatsapp_sandbox, default: true) } }

    def whatsapp_text
      within_tenant(org) do
        contact.update!(phone: "(11) 98888-7777")
        Privacy::RecordConsent.call(contact: contact, channel: "whatsapp", status: "opted_in", source: "Site")
        Messaging::Enqueue.call(contact: contact, lead: lead, channel: "whatsapp", account: whatsapp, body: "Oi",
          idempotency_key: SecureRandom.hex)
      end
    end

    it "falha fora da janela de 24 h da última mensagem do contato" do
      message = whatsapp_text
      message.conversation.update!(last_inbound_at: 25.hours.ago)
      deliver(message)
      expect(message.reload).to have_attributes(status: "failed", error_code: "outside_window")
    end

    it "sai dentro da janela" do
      message = whatsapp_text
      message.conversation.update!(last_inbound_at: 2.hours.ago)
      deliver(message)
      expect(message.reload.status).to eq("sent")
    end
  end

  it "o job enfileirado após o commit entrega a mensagem" do
    perform_enqueued_jobs { enqueue }
    expect(within_tenant(org) { Message.last.status }).to eq("sent")
  end
end
