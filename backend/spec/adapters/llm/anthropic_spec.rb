require "rails_helper"

RSpec.describe Llm::Anthropic do
  let(:responder) { ->(_request) { [ 200, message(text: JSON.generate("resumo" => "ok")) ] } }
  let(:server) { FakeHttp.start { |request| responder.call(request) } }
  let(:adapter) { described_class.new(api_key: "chave-de-teste", base_url: server.url, max_retries: 0) }
  let(:schema) do
    { "type" => "object", "additionalProperties" => false, "required" => [ "resumo" ],
      "properties" => { "resumo" => { "type" => "string" } } }
  end

  after { server.stop }

  def message(text:, stop_reason: "end_turn", model: "claude-opus-5-5")
    { "id" => "msg_1", "type" => "message", "role" => "assistant", "model" => model,
      "content" => [ { "type" => "text", "text" => text } ], "stop_reason" => stop_reason, "stop_sequence" => nil,
      "usage" => { "input_tokens" => 1200, "output_tokens" => 300, "cache_read_input_tokens" => 100,
                   "cache_creation_input_tokens" => 0 } }
  end

  def generate
    adapter.generate(feature: "lead_summary", system: "Você é um copiloto.", input: "<dados>{}</dados>",
      schema: schema, max_tokens: 4000, effort: "medium")
  end

  it "envia modelo, esquema, effort e fallback, e lê a saída e o consumo" do
    result = generate

    body = server.requests.last.json
    expect(server.requests.last.path).to start_with("/v1/messages")
    expect(body).to include("model" => "claude-opus-5-5", "max_tokens" => 4000, "fallbacks" => "default")
    expect(body["output_config"]).to eq("effort" => "medium", "format" => { "type" => "json_schema", "schema" => schema })
    expect(body["system"]).to eq("Você é um copiloto.")
    expect(body["messages"]).to eq([ { "role" => "user", "content" => "<dados>{}</dados>" } ])
    expect(server.requests.last.headers["anthropic-beta"]).to include("server-side-fallback-2026-07-01")

    expect(result.output).to eq("resumo" => "ok")
    expect(result).to have_attributes(model: "claude-opus-5-5", input_tokens: 1200, output_tokens: 300,
      cache_read_tokens: 100, stop_reason: "end_turn")
  end

  it "passa os limites de tamanho para a descrição, que é o que a saída estruturada aceita" do
    limited = { "type" => "object", "additionalProperties" => false, "required" => %w[resumo pontos nota],
                "properties" => { "resumo" => { "type" => "string", "maxLength" => 600 },
                                  "pontos" => { "type" => "array", "maxItems" => 5, "items" => { "type" => "string", "maxLength" => 200 } },
                                  "nota" => { "type" => "integer", "minimum" => 0, "maximum" => 100 } } }
    adapter.generate(feature: "lead_summary", system: "s", input: "i", schema: limited, max_tokens: 10, effort: "low")

    sent = server.requests.last.json.dig("output_config", "format", "schema", "properties")
    expect(sent["resumo"]).to eq("type" => "string", "description" => "Até 600 caracteres.")
    expect(sent["pontos"]).to eq("type" => "array", "description" => "Até 5 itens.",
      "items" => { "type" => "string", "description" => "Até 200 caracteres." })
    expect(sent["nota"]).to eq("type" => "integer", "description" => "De 0 a 100.")
  end

  it "registra o modelo que respondeu quando o fallback entra" do
    stub = ->(_request) { [ 200, message(text: JSON.generate("resumo" => "ok"), model: "claude-opus-4-8") ] }
    server = FakeHttp.start { |request| stub.call(request) }
    adapter = described_class.new(api_key: "x", base_url: server.url, max_retries: 0)
    result = adapter.generate(feature: "lead_summary", system: "s", input: "i", schema: schema, max_tokens: 10, effort: "low")
    expect(result.model).to eq("claude-opus-4-8")
  ensure
    server&.stop
  end

  context "quando o provedor está sobrecarregado" do
    let(:responder) { ->(_request) { [ 529, { "type" => "error", "error" => { "type" => "overloaded_error", "message" => "Overloaded" } } ] } }

    it { expect { generate }.to raise_error(Llm::Errors::Unavailable) }
  end

  context "quando a chave é recusada" do
    let(:responder) { ->(_request) { [ 401, { "type" => "error", "error" => { "type" => "authentication_error", "message" => "x" } } ] } }

    it { expect { generate }.to raise_error(Llm::Errors::Misconfigured) }
  end

  context "quando o modelo recusa" do
    let(:responder) { ->(_request) { [ 200, message(text: "", stop_reason: "refusal") ] } }

    it { expect { generate }.to raise_error(Llm::Errors::Refused) }
  end

  context "quando a saída não é JSON" do
    let(:responder) { ->(_request) { [ 200, message(text: "oi") ] } }

    it { expect { generate }.to raise_error(Llm::Errors::InvalidOutput) }
  end

  context "quando a saída foi cortada" do
    let(:responder) { ->(_request) { [ 200, message(text: "{\"resumo\": \"a", stop_reason: "max_tokens") ] } }

    it { expect { generate }.to raise_error(Llm::Errors::InvalidOutput) }
  end
end
