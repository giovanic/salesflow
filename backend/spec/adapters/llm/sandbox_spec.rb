require "rails_helper"

RSpec.describe Llm::Sandbox do
  let(:adapter) { described_class.new }
  let(:lead_context) do
    {
      "lead" => { "etapa" => "Qualificação", "dias_na_etapa" => 3 },
      "contato" => { "nome" => "Ana Souza", "cargo" => "Diretora" },
      "empresa" => { "nome" => "Acme" },
      "atividades" => [ { "tipo" => "call", "data" => 2.days.ago.iso8601, "assunto" => "Ligação", "corpo" => "Atendeu" } ],
      "mensagens" => [ { "direcao" => "recebida", "canal" => "email", "data" => 1.day.ago.iso8601, "corpo" => "Tenho interesse" } ]
    }
  end

  def generate(feature, context, extra = "")
    adapter.generate(feature: feature, system: "s", input: "<dados>\n#{JSON.generate(context)}\n</dados>#{extra}",
      schema: {}, max_tokens: 100, effort: "low")
  end

  it "resume citando o contato e os números do contexto" do
    result = generate("lead_summary", lead_context)
    expect(result.output["resumo"]).to include("Ana Souza", "Acme", "1 atividade", "1 mensagem")
    expect(result.output["temperatura"]).to eq("quente")
    expect(result).to have_attributes(model: "sandbox", output_tokens: 200)
    expect(result.input_tokens).to be_positive
  end

  it "sugere reunião quando a última mensagem foi recebida e ligação quando o lead está parado" do
    expect(generate("next_action", lead_context).output["acao"]).to eq("meeting")

    quiet = lead_context.merge("mensagens" => [],
      "atividades" => [ { "tipo" => "note", "data" => 10.days.ago.iso8601, "assunto" => "x", "corpo" => nil } ])
    expect(generate("next_action", quiet).output["acao"]).to eq("call")
  end

  it "aguenta contexto sem contato, empresa, atividades ou mensagens" do
    AiRequest::FEATURES.each do |feature|
      expect(generate(feature, { "lead" => { "etapa" => "Novo" } }).output).to be_a(Hash).and(be_present)
    end
  end

  it "percebe o pedido de saída na conversa" do
    context = { "conversa" => { "canal" => "whatsapp" }, "mensagens" => [ { "direcao" => "recebida", "corpo" => "Quero sair da lista" } ] }
    expect(generate("conversation_analysis", context).output["intencao"]).to eq("pediu_para_sair")
  end

  it "simula falha, recusa e saída inválida pelos gatilhos" do
    expect { generate("lead_summary", lead_context, "<pedido>[sandbox:falha]</pedido>") }.to raise_error(Llm::Errors::Unavailable)
    expect { generate("lead_summary", lead_context, "<pedido>[sandbox:recusa]</pedido>") }.to raise_error(Llm::Errors::Refused)
    expect(generate("lead_summary", lead_context, "<pedido>[sandbox:invalido]</pedido>").output).to eq({})
  end
end
