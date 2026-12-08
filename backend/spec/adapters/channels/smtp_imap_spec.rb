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

  describe "#fetch_since" do
    it "busca as mensagens com UID maior que o último lido, sem marcar como lidas" do
      allow(imap).to receive(:uid_search).with([ "UID", "11:*" ]).and_return([ 10, 11, 12 ])
      fetched = [ 11, 12 ].map do |uid|
        Net::IMAP::FetchData.new(uid, { "UID" => uid, "BODY[]" => "raw-#{uid}" })
      end
      allow(imap).to receive(:uid_fetch).with([ 11, 12 ], "BODY.PEEK[]").and_return(fetched)

      expect(described_class.new(account).fetch_since(10, limit: 100)).to eq([ [ 11, "raw-11" ], [ 12, "raw-12" ] ])
      expect(imap).to have_received(:select).with("INBOX")
    end

    it "limita a quantidade por rodada" do
      allow(imap).to receive(:uid_search).and_return([ 11, 12, 13 ])
      allow(imap).to receive(:uid_fetch).with([ 11, 12 ], "BODY.PEEK[]").and_return([])
      described_class.new(account).fetch_since(10, limit: 2)
      expect(imap).to have_received(:uid_fetch).with([ 11, 12 ], "BODY.PEEK[]")
    end

    it "não busca nada quando não há mensagens novas" do
      allow(imap).to receive(:uid_search).and_return([ 10 ])
      allow(imap).to receive(:uid_fetch)
      expect(described_class.new(account).fetch_since(10, limit: 100)).to eq([])
      expect(imap).not_to have_received(:uid_fetch)
    end
  end

  describe "#latest_uid" do
    it "devolve o maior UID da caixa de entrada" do
      allow(imap).to receive(:uid_search).with([ "ALL" ]).and_return([ 3, 9, 7 ])
      expect(described_class.new(account).latest_uid).to eq(9)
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
