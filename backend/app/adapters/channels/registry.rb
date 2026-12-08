module Channels
  # Adaptador de cada provedor. Interface comum:
  #   test_connection → true (ou levanta Channels::Errors::*)
  #   deliver(message) → Channels::Result
  #   sync_templates → Array<Hash> (só WhatsApp)
  module Registry
    ADAPTERS = { "smtp_imap" => "Channels::SmtpImap", "whatsapp_cloud" => "Channels::WhatsappCloud",
                 "sandbox" => "Channels::Sandbox" }.freeze

    def self.for(account) = ADAPTERS.fetch(account.provider).constantize.new(account)
  end
end
