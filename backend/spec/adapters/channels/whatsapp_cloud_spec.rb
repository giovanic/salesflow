require "rails_helper"

RSpec.describe Channels::WhatsappCloud do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, :whatsapp) } }
  let(:server) { FakeHttp.start { |request| responder.call(request) } }
  let(:responder) { ->(_request) { [ 200, { "id" => "1098765", "display_phone_number" => "+55 11 4000-0000" } ] } }

  around do |example|
    previous = Rails.configuration.x.whatsapp_api_url
    Rails.configuration.x.whatsapp_api_url = server.url
    example.run
  ensure
    Rails.configuration.x.whatsapp_api_url = previous
    server.stop
  end

  describe "#test_connection" do
    it "consulta o número com o token no cabeçalho" do
      expect(described_class.new(account).test_connection).to be(true)
      request = server.requests.last
      expect(request.path).to eq("/1098765")
      expect(request.headers["authorization"]).to eq("Bearer EAAG-token")
    end

    context "com token recusado" do
      let(:responder) { ->(_request) { [ 401, { "error" => { "code" => 190, "message" => "Invalid OAuth access token" } } ] } }

      it "levanta AuthFailed" do
        expect { described_class.new(account).test_connection }
          .to raise_error(Channels::Errors::AuthFailed, /Invalid OAuth/)
      end
    end

    context "com o provedor fora do ar" do
      let(:responder) { ->(_request) { [ 503, { "error" => { "message" => "Service unavailable" } } ] } }

      it "levanta Transient" do
        expect { described_class.new(account).test_connection }.to raise_error(Channels::Errors::Transient)
      end
    end
  end
end
