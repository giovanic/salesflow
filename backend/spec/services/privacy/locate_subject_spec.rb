require "rails_helper"

RSpec.describe Privacy::LocateSubject do
  let(:org) { create_organization }
  let(:other_org) { create_organization }

  def locate(**args)
    within_tenant(org) { described_class.call(email: nil, phone: nil, **args) }
  end

  it "acha o contato do e-mail e o contato do telefone, dizendo por onde casou" do
    by_email = within_tenant(org) { create(:contact, email: "ana@x.com.br") }
    by_phone = within_tenant(org) { create(:contact, email: nil, phone: "(11) 98888-7777") }
    within_tenant(org) { create(:contact) }

    result = locate(email: " Ana@X.com.br ", phone: "+55 11 98888-7777")

    expect(result.to_h { |item| [ item[:contact].id, item[:matched_by] ] })
      .to eq(by_email.id => %w[email], by_phone.id => %w[phone])
  end

  it "acha o contato só pelas mensagens trocadas e conta o que está ligado a ele" do
    contact = within_tenant(org) do
      contact = create(:contact, email: "novo@x.com.br")
      lead = create(:lead, contact: contact)
      create(:activity, lead: lead)
      create(:meeting, lead: lead, assigned_to: User.first)
      conversation = Conversation.create!(contact: contact, channel: "email")
      conversation.messages.create!(contact: contact, channel: "email", direction: "inbound", status: "received",
        from_address: "Ana <Antigo@x.com.br>", body: "Oi")
      contact
    end

    result = locate(email: "antigo@x.com.br")

    expect(result.sole).to include(contact: contact, matched_by: %w[message], leads_count: 1, conversations_count: 1,
      meetings_count: 1, activities_count: 1)
  end

  it "não casa um endereço que só contém o procurado" do
    within_tenant(org) do
      contact = create(:contact, email: "outro@x.com.br")
      conversation = Conversation.create!(contact: contact, channel: "email")
      conversation.messages.create!(contact: contact, channel: "email", direction: "inbound", status: "received",
        from_address: "mariana@x.com.br", body: "Oi")
    end
    expect(locate(email: "ana@x.com.br")).to be_empty
  end

  it "ignora outra organização e contato já anonimizado" do
    within_tenant(other_org) { create(:contact, email: "ana@x.com.br") }
    within_tenant(org) { create(:contact, email: "ana@x.com.br").update_column(:anonymized_at, Time.current) }

    expect(locate(email: "ana@x.com.br")).to be_empty
    expect(locate).to be_empty
  end
end
