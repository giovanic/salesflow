require "rails_helper"

RSpec.describe "Recursos de IA de reunião e cadência" do
  include CadenceHelpers

  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let(:executive) { create(:user) }
  let(:manager) { create(:user) }
  let(:lead) { within_tenant(org) { create(:lead, owner: sdr, contact: create(:contact, name: "Ana Souza")) } }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: executive, role: "account_executive")
    add_member(org, user: manager, role: "sales_manager")
    enable_ai(org)
  end

  it "o executivo da reunião prepara a reunião, mesmo sem ver todos os leads" do
    meeting = within_tenant(org) { create(:meeting, lead: lead, booked_by: sdr, assigned_to: executive) }
    request = ai_run(org, executive, "meeting_prep", meeting.id)

    expect(request.status).to eq("succeeded")
    expect(request.result["contexto"]).to include("Ana Souza")
    expect(Ai::SchemaValidator.errors(Ai::Features::MeetingPrep.schema, request.result)).to be_empty
  end

  it "reunião de outra pessoa é 404" do
    other = create(:user)
    add_member(org, user: other, role: "account_executive")
    meeting = within_tenant(org) { create(:meeting, lead: lead, booked_by: sdr, assigned_to: executive) }
    expect { ai_run(org, other, "meeting_prep", meeting.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  context "rascunho de passo de cadência" do
    let(:cadence) { build_cadence(org, steps: [ email_step ]) }

    it "gestor recebe um rascunho com variáveis válidas" do
      request = ai_run(org, manager, "cadence_step_draft", cadence.id, { "posicao" => 2, "instrucao" => "Follow-up curto" })

      expect(request.status).to eq("succeeded")
      expect(request.result["corpo"]).to include("{{contato.primeiro_nome}}")
      expect(Ai::SchemaValidator.errors(Ai::Features::CadenceStepDraft.schema, request.result)).to be_empty
    end

    it "SDR sem campaigns.manage não pede" do
      expect { ai_run(org, sdr, "cadence_step_draft", cadence.id) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "variável desconhecida no rascunho é saída inválida" do
      output = { "assunto" => "Oi", "corpo" => "Seu CPF é {{contato.cpf}}" }
      expect(Ai::Features::CadenceStepDraft.output_errors(output, cadence)).to include(match(/contato.cpf/))
    end

    it "o contexto não leva dados de lead" do
      lead
      context = within_tenant(org) { Ai::Features::CadenceStepDraft.build_context(auth_context(manager, org), cadence, {}) }
      expect(JSON.generate(context)).not_to include("Ana Souza")
      expect(context["passos_anteriores"].size).to eq(1)
    end
  end
end
