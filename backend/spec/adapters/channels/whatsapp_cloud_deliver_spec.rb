require "rails_helper"

RSpec.describe Channels::WhatsappCloud, "envio" do
  let!(:org) { create_organization }
  let(:account) { within_tenant(org) { create(:channel_account, :whatsapp, default: true) } }
  let(:contact) { within_tenant(org) { create(:contact, phone: "(11) 98888-7777") } }
  let(:server) { FakeHttp.start { |request| responder.call(request) } }
  let(:responder) { ->(_request) { [ 200, { "messages" => [ { "id" => "wamid.HBg" } ] } ] } }

  around do |example|
    previous = Rails.configuration.x.whatsapp_api_url
    Rails.configuration.x.whatsapp_api_url = server.url
    example.run
  ensure
    Rails.configuration.x.whatsapp_api_url = previous
    server.stop
  end

  def message(**options)
    within_tenant(org) do
      Privacy::RecordConsent.call(contact: contact, channel: "whatsapp", status: "opted_in", source: "Site")
      Messaging::Enqueue.call(contact: contact, lead: nil, channel: "whatsapp", account: account, body: "Olá Ana",
        idempotency_key: SecureRandom.hex, **options)
    end
  end

  it "envia modelo aprovado com os parâmetros do corpo" do
    result = described_class.new(account).deliver(message(template: { name: "primeiro_contato", language: "pt_BR",
      params: [ "Ana", "Sofia" ] }))

    request = server.requests.last
    expect(request.path).to eq("/1098765/messages")
    expect(request.json).to eq(
      "messaging_product" => "whatsapp", "to" => "5511988887777", "type" => "template",
      "template" => { "name" => "primeiro_contato", "language" => { "code" => "pt_BR" },
                      "components" => [ { "type" => "body", "parameters" => [
                        { "type" => "text", "text" => "Ana" }, { "type" => "text", "text" => "Sofia" }
                      ] } ] }
    )
    expect(result.provider_message_id).to eq("wamid.HBg")
  end

  it "envia texto livre" do
    described_class.new(account).deliver(message)
    expect(server.requests.last.json).to include("type" => "text", "text" => { "body" => "Olá Ana" })
  end

  context "com número sem WhatsApp" do
    let(:responder) do
      ->(_request) { [ 400, { "error" => { "code" => 131_026, "message" => "Message undeliverable" } } ] }
    end

    it "levanta falha permanente com o código" do
      expect { described_class.new(account).deliver(message) }
        .to raise_error(Channels::Errors::Permanent) { |error| expect(error.code).to eq(131_026) }
    end
  end

  describe "#sync_templates" do
    let(:responder) do
      lambda do |_request|
        [ 200, { "data" => [
          { "name" => "primeiro_contato", "language" => "pt_BR", "status" => "APPROVED",
            "components" => [ { "type" => "BODY", "text" => "Olá {{1}}, aqui é {{2}}." } ] },
          { "name" => "rascunho", "language" => "pt_BR", "status" => "PENDING", "components" => [] }
        ] } ]
      end
    end

    it "lista só os aprovados, com o corpo e a quantidade de parâmetros" do
      templates = described_class.new(account).sync_templates
      expect(server.requests.last.path).to start_with("/2098765/message_templates")
      expect(templates).to eq([ { "name" => "primeiro_contato", "language" => "pt_BR",
                                  "body" => "Olá {{1}}, aqui é {{2}}.", "params_count" => 2 } ])
    end
  end
end
