require "rails_helper"

RSpec.describe Ai::SchemaValidator do
  let(:schema) do
    {
      "type" => "object", "additionalProperties" => false, "required" => %w[resumo pontos temperatura nota rascunho],
      "properties" => {
        "resumo" => { "type" => "string", "maxLength" => 10 },
        "pontos" => { "type" => "array", "maxItems" => 2, "items" => { "type" => "string", "maxLength" => 5 } },
        "temperatura" => { "type" => "string", "enum" => %w[frio morno quente] },
        "nota" => { "type" => "integer", "minimum" => 0, "maximum" => 100 },
        "rascunho" => { "type" => %w[string null] }
      }
    }
  end
  let(:valid) { { "resumo" => "ok", "pontos" => [ "a" ], "temperatura" => "frio", "nota" => 10, "rascunho" => nil } }

  it "aceita o que segue o esquema" do
    expect(described_class.errors(schema, valid)).to be_empty
  end

  it "aponta cada desvio com o caminho" do
    data = valid.merge("extra" => 1, "temperatura" => "fervendo", "resumo" => "x" * 11, "nota" => 101,
      "pontos" => [ "a", "abcdef", "c" ], "rascunho" => 3).except("nota").merge("nota" => 101)
    errors = described_class.errors(schema, data)

    expect(errors).to include("extra: não permitido", "temperatura: enum", "resumo: maxLength", "nota: maximum",
      "pontos: maxItems", "pontos[1]: maxLength", "rascunho: type")
  end

  it "exige os campos obrigatórios" do
    expect(described_class.errors(schema, valid.except("resumo"))).to include("resumo: obrigatório")
    expect(described_class.errors(schema, "texto")).to eq([ "$: type" ])
  end
end
