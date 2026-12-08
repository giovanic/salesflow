require "rails_helper"
require Rails.root.join("db/migrate/20261207100100_create_privacy_tables")

RSpec.describe CreatePrivacyTables do
  let!(:org) { create_organization }

  it "preenche phone_e164 dos contatos existentes com a mesma regra de Privacy::Phone" do
    phones = [ "(11) 98888-7777", "+55 11 988887777", "55 (11) 98888-7777", "011 98888-7777", "(21) 3333-4444",
               "+1 (415) 555-0100", "98888-7777", "55 98888-7777" ]
    contacts = within_tenant(org) { phones.map { |phone| create(:contact, phone: phone) } }
    Contact.unscoped.update_all(phone_e164: nil)

    ActiveRecord::Migration.suppress_messages { described_class.new.send(:backfill_phone_e164) }

    contacts.each do |contact|
      stored = Contact.unscoped.where(id: contact.id).pick(:phone_e164)
      expect(stored).to eq(Privacy::Phone.e164(contact.phone)), "telefone #{contact.phone.inspect}"
    end
  end
end
