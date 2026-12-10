require "rails_helper"

RSpec.describe "Recursos de IA da conversa" do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }
  let(:reader) { create(:user) }
  let(:lead) { within_tenant(org) { create(:lead, owner: sdr, contact: create(:contact, name: "Ana Souza", email: "ana@x.com")) } }
  let(:conversation) { ai_inbound(org, lead, body: "Quero sair da lista").conversation }

  before do
    add_member(org, user: sdr, role: "sdr")
    within_tenant(org) do
      role = Role.create!(name: "Só lê a caixa", permissions: %w[leads.read_all inbox.read ai.use])
      add_member(org, user: reader, role: role.key)
    end
    enable_ai(org)
  end

  it "a análise percebe o pedido de saída" do
    request = ai_run(org, sdr, "conversation_analysis", conversation.id)

    expect(request.status).to eq("succeeded")
    expect(request.result).to include("intencao" => "pediu_para_sair")
    expect(Ai::SchemaValidator.errors(Ai::Features::ConversationAnalysis.schema, request.result)).to be_empty
  end

  it "a sugestão de resposta de e-mail traz assunto e corpo no tom pedido" do
    request = ai_run(org, sdr, "reply_draft", conversation.id, { "tom" => "formal" })

    expect(request.status).to eq("succeeded")
    expect(request.params).to eq("tom" => "formal")
    expect(request.result["assunto"]).to start_with("Re:")
    expect(Ai::SchemaValidator.errors(Ai::Features::ReplyDraft.schema, request.result)).to be_empty
  end

  it "tom desconhecido é recusado" do
    expect { ai_run(org, sdr, "reply_draft", conversation.id, { "tom" => "bravo" }) }
      .to raise_error(ApplicationError::BusinessRule, /[Tt]om/) { |e| expect(e.code).to eq("validation_failed") }
  end

  it "sugerir resposta exige inbox.reply" do
    expect { ai_run(org, reader, "reply_draft", conversation.id) }.to raise_error(Pundit::NotAuthorizedError)
    expect(ai_run(org, reader, "conversation_analysis", conversation.id).status).to eq("succeeded")
  end

  it "WhatsApp fora da janela de 24 h não recebe sugestão de texto livre" do
    whatsapp = within_tenant(org) do
      account = create(:channel_account, channel: "whatsapp", settings: { "phone_number_id" => "1" })
      lead.contact.update!(phone: "(11) 98888-7777")
      Messaging::RecordInbound.call(account: account, channel: "whatsapp", from_address: "5511988887777", body: "Oi",
        external_id: "wamid.1", received_at: 25.hours.ago).conversation
    end

    expect { ai_run(org, sdr, "reply_draft", whatsapp.id) }
      .to raise_error(ApplicationError::BusinessRule) { |e| expect(e.code).to eq("whatsapp_window_closed") }
  end
end
