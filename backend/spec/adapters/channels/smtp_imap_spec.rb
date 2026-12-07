require "rails_helper"

RSpec.describe Channels::SmtpImap do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, :smtp_imap) } }
  let(:smtp) { instance_double(Net::SMTP, enable_starttls_auto: nil, enable_tls: nil, open_timeout: nil, read_timeout: nil) }
  let(:imap) { instance_double(Net::IMAP, login: nil, select: nil, logout: nil, disconnect: nil) }

  before do
    allow(smtp).to receive(:open_timeout=)
    allow(smtp).to receive(:read_timeout=)
    allow(smtp).to receive(:start).and_yield(smtp)
    allow(Net::SMTP).to receive(:new).with("smtp.empresa.com.br", 587).and_return(smtp)
    allow(Net::IMAP).to receive(:new).with("imap.empresa.com.br", port: 993, ssl: true, open_timeout: 10).and_return(imap)
  end

  describe "#deliver" do
    let(:contact) { within_tenant(org) { create(:contact, email: "ana@cliente.com.br") } }
    let(:message) do
      within_tenant(org) do
        Messaging::Enqueue.call(contact: contact, lead: nil, channel: "email", account: account, subject: "Oi",
          body: "Olá", idempotency_key: "k")
      end
    end

    it "envia pela sessão SMTP da caixa com o Message-ID da mensagem" do
      allow(smtp).to receive(:send_message)
      result = within_tenant(org) { described_class.new(account).deliver(message) }

      expect(smtp).to have_received(:send_message)
        .with(a_string_including("Message-ID: #{message.email_message_id}"), "sdr@empresa.com.br", "ana@cliente.com.br")
      expect(result.provider_message_id).to eq(message.email_message_id)
    end

    it "trata destinatário recusado (550) como falha permanente" do
      allow(smtp).to receive(:send_message).and_raise(Net::SMTPFatalError.new("550 5.1.1 caixa inexistente"))
      expect { within_tenant(org) { described_class.new(account).deliver(message) } }
        .to raise_error(Channels::Errors::Permanent) { |error| expect(error.code).to eq("550") }
    end
  end

  describe "#test_connection" do
    it "autentica no SMTP e abre a caixa de entrada no IMAP" do
      expect(described_class.new(account).test_connection).to be(true)
      expect(smtp).to have_received(:start).with("empresa.com.br", "sdr@empresa.com.br", "senha-smtp", :login)
      expect(imap).to have_received(:login).with("sdr@empresa.com.br", "senha-imap")
      expect(imap).to have_received(:select).with("INBOX")
    end

    it "trata senha SMTP recusada como credencial recusada" do
      allow(smtp).to receive(:start).and_raise(Net::SMTPAuthenticationError.new("535 5.7.8 recusada"))
      expect { described_class.new(account).test_connection }.to raise_error(Channels::Errors::AuthFailed, /SMTP/)
    end

    it "trata login IMAP recusado como credencial recusada" do
      response = Net::IMAP::TaggedResponse.new("A1", "NO", Net::IMAP::ResponseText.new(nil, "LOGIN failed"), "")
      allow(imap).to receive(:login).and_raise(Net::IMAP::NoResponseError.new(response))
      expect { described_class.new(account).test_connection }.to raise_error(Channels::Errors::AuthFailed, /IMAP/)
    end

    it "trata servidor inacessível como falha temporária" do
      allow(smtp).to receive(:start).and_raise(Errno::ECONNREFUSED)
      expect { described_class.new(account).test_connection }.to raise_error(Channels::Errors::Transient)
    end
  end
end
