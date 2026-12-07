require "rails_helper"

RSpec.describe Channels::HttpClient do
  it "devolve status e JSON da resposta" do
    server = FakeHttp.start { |_request| [ 200, { "ok" => true } ] }
    response = described_class.request(:post, "#{server.url}/x", body: { a: 1 }, headers: { "Authorization" => "Bearer t" })

    expect(response.status).to eq(200)
    expect(response.json).to eq("ok" => true)
    expect(server.requests.last.json).to eq("a" => 1)
  ensure
    server&.stop
  end

  it "trata tempo esgotado como falha temporária" do
    server = FakeHttp.start { |_request| [ 200, {}, 0.5 ] }
    expect { described_class.request(:get, "#{server.url}/lento", timeout: 0.1) }
      .to raise_error(Channels::Errors::Transient, /tempo/i)
  ensure
    server&.stop
  end

  it "trata conexão recusada como falha temporária" do
    port = TCPServer.open("127.0.0.1", 0) { |s| s.addr[1] }
    expect { described_class.request(:get, "http://127.0.0.1:#{port}/") }.to raise_error(Channels::Errors::Transient)
  end
end
