require "rails_helper"

RSpec.describe Privacy::AccessReport do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  around { |example| Current.set(organization: org, user: owner) { within_tenant(org) { example.run } } }

  let(:company) { create(:company, name: "Padaria Sol") }
  let(:contact) { create(:contact, name: "Ana Titular", email: "ana@x.com.br", phone: "11988887777", company: company) }
  let(:request) { create(:privacy_request, subject_name: "Ana Titular", subject_email: "ana@x.com.br", contact_ids: [ contact.id ]) }

  before do
    create(:contact, name: "Marcos Colega", email: "marcos@x.com.br", company: company)
    lead = create(:lead, contact: contact, owner: owner, source: "Feira")
    create(:activity, lead: lead, kind: "call", subject: "Primeira ligação", body: "<script>alert(1)</script>")
    create(:meeting, lead: lead, assigned_to: owner, location: "Online")
    conversation = Conversation.create!(contact: contact, lead: lead, channel: "email", subject: "Proposta")
    conversation.messages.create!(contact: contact, channel: "email", direction: "inbound", status: "received", body: "Tenho interesse",
      from_address: "ana@x.com.br", received_at: Time.utc(2026, 12, 10, 12))
    Privacy::RecordConsent.call(contact: contact, channel: "email", status: "opted_in", source: "Formulário")
    Suppression.create!(channel: "phone", address: "+5511988887777", reason: "manual")
  end

  it "reúne no JSON tudo do titular e nada de outras pessoas" do
    create(:channel_account, :smtp_imap)
    create(:channel_account, :whatsapp)
    enable_ai(org)

    json = described_class.call(request)[:json]
    data = JSON.parse(json)

    expect(data).to include("organizacao" => org.name, "titular" => include("nome" => "Ana Titular"))
    expect(data["contatos"].sole).to include("email" => "ana@x.com.br", "empresa" => "Padaria Sol", "base_legal" => "Legítimo interesse")
    expect(data["contatos"].sole["consentimentos"].sole).to include("canal" => "E-mail", "situacao" => "Aceitou receber")
    expect(data["leads"].sole).to include("origem" => "Feira")
    expect(data["atividades"].sole).to include("tipo" => "Ligação")
    expect(data["reunioes"].sole).to include("situacao" => "Agendada", "local" => "Online")
    expect(data["conversas"].sole["mensagens"].sole).to include("data" => "10/12/2026 09:00", "texto" => "Tenho interesse")
    expect(data["supressoes"].sole).to include("canal" => "Ligação")
    expect(data["compartilhamento"].pluck("com")).to eq([ "SalesFlow", "Provedor de e-mail da organização", "Meta (WhatsApp)", "Anthropic (EUA) — IA" ])
    expect(json).not_to include("marcos@x.com.br", "Marcos Colega")
  end

  it "o HTML tem as seções, escapa o conteúdo e só lista quem recebe dado de fato" do
    html = described_class.call(request)[:html]

    expect(html).to include("Ana Titular", "Com quem compartilhamos", "Tenho interesse", "&lt;script&gt;")
    expect(html).not_to include("<script>", "Meta (WhatsApp)", "Anthropic", "Marcos Colega")
  end
end
