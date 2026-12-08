require "rails_helper"

RSpec.describe "Recursos de IA do lead" do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let(:lead) { within_tenant(org) { create(:lead, owner: sdr, contact: create(:contact, name: "Ana Souza", email: "ana@x.com")) } }

  before do
    add_member(org, user: sdr, role: "sdr")
    enable_ai(org)
  end

  it "próxima ação sai no esquema e sugere reunião quando o contato respondeu" do
    ai_inbound(org, lead, body: "Tenho interesse, podemos conversar?")
    request = ai_run(org, sdr, "next_action", lead.id)

    expect(request.status).to eq("succeeded")
    expect(request.result).to include("acao" => "meeting", "quando" => "hoje")
    expect(Ai::SchemaValidator.errors(Ai::Features::NextAction.schema, request.result)).to be_empty
  end

  it "próxima ação com etapa que não existe é recusada" do
    feature = Ai::Features::NextAction
    output = { "acao" => "move_stage", "titulo" => "Mover", "motivo" => "x", "quando" => "hoje", "rascunho" => nil,
               "etapa_sugerida" => "Etapa inventada" }
    expect(within_tenant(org) { feature.output_errors(output, lead) }).to include(match(/etapa_sugerida/))
    expect(within_tenant(org) { feature.output_errors(output.merge("etapa_sugerida" => "Qualificado"), lead) }).to be_empty
  end

  it "qualificação traz os quatro critérios" do
    request = ai_run(org, sdr, "qualification", lead.id)

    expect(request.status).to eq("succeeded")
    expect(request.result["criterios"].map { |c| c["criterio"] }).to eq(%w[orcamento autoridade necessidade prazo])
    expect(Ai::SchemaValidator.errors(Ai::Features::Qualification.schema, request.result)).to be_empty
  end

  it "qualificação com critério repetido é recusada" do
    output = within_tenant(org) { Llm::Sandbox::Outputs.new({}).qualification }
    output["criterios"][1] = output["criterios"][0]
    expect(Ai::Features::Qualification.output_errors(output, lead)).to include(match(/criterios/))
  end
end
