require "rails_helper"

RSpec.describe Privacy::Eligibility do
  let!(:org) { create_organization }

  def check(contact, channel) = within_tenant(org) { described_class.check(contact: contact, channel: channel) }

  def contact(**attributes)
    within_tenant(org) { create(:contact, phone: "(11) 98888-7777", **attributes) }
  end

  describe "e-mail" do
    it "libera com legítimo interesse e sem descadastro" do
      verdict = check(contact(email: "ana@cliente.com.br"), "email")
      expect(verdict.ok).to be(true)
      expect(verdict.address).to eq("ana@cliente.com.br")
    end

    it "bloqueia sem endereço" do
      expect(check(contact(email: nil), "email").reason).to eq("no_address")
    end

    it "bloqueia quem recusou o canal" do
      person = contact
      within_tenant(org) { Privacy::RecordConsent.call(contact: person, channel: "email", status: "opted_out", source: "Pediu") }
      expect(check(person, "email").reason).to eq("opted_out")
    end

    it "bloqueia o endereço suprimido mesmo em outro contato (excluído e importado de novo)" do
      first = contact(email: "ana@cliente.com.br")
      within_tenant(org) do
        Privacy::Suppress.call(channel: "email", address: "ANA@cliente.com.br", reason: "unsubscribed")
        first.destroy!
      end
      again = contact(email: "ana@cliente.com.br")
      expect(check(again, "email")).to have_attributes(ok: false, reason: "suppressed")
    end
  end

  describe "WhatsApp" do
    it "exige consentimento" do
      expect(check(contact, "whatsapp").reason).to eq("no_consent")
    end

    it "libera com consentimento e devolve o número em E.164" do
      person = contact
      within_tenant(org) { Privacy::RecordConsent.call(contact: person, channel: "whatsapp", status: "opted_in", source: "Site") }
      expect(check(person, "whatsapp")).to have_attributes(ok: true, address: "+5511988887777")
    end

    it "bloqueia o número suprimido em qualquer formato" do
      person = contact
      within_tenant(org) do
        Privacy::RecordConsent.call(contact: person, channel: "whatsapp", status: "opted_in", source: "Site")
        Privacy::Suppress.call(channel: "whatsapp", address: "+55 11 988887777", reason: "whatsapp_opt_out")
      end
      expect(check(person.reload, "whatsapp").reason).to eq("opted_out")
    end
  end

  describe "ligação" do
    it "libera com telefone e bloqueia o número suprimido" do
      person = contact
      expect(check(person, "phone").ok).to be(true)
      within_tenant(org) { Privacy::Suppress.call(channel: "phone", address: "11988887777", reason: "unsubscribed") }
      expect(check(person.reload, "phone").ok).to be(false)
    end
  end

  it "não confunde organizações" do
    person = contact(email: "ana@cliente.com.br")
    other = create_organization
    within_tenant(other) { Privacy::Suppress.call(channel: "email", address: "ana@cliente.com.br", reason: "manual") }
    expect(check(person, "email").ok).to be(true)
  end

  describe Privacy::Suppress do
    it "é idempotente e marca o consentimento dos contatos com o endereço" do
      person = contact(email: "ana@cliente.com.br")
      within_tenant(org) do
        2.times { Privacy::Suppress.call(channel: "email", address: "ana@cliente.com.br", reason: "unsubscribed") }
        expect(Suppression.count).to eq(1)
        expect(person.consents.find_by(channel: "email").status).to eq("opted_out")
      end
    end
  end
end
