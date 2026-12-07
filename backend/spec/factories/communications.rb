# Comunicações (Sprint 4). Como no CRM, crie dentro de `within_tenant(org) { ... }`.
FactoryBot.define do
  factory :channel_account do
    channel { "email" }
    provider { "sandbox" }
    sequence(:name) { |n| "Conta #{n}" }
    status { "active" }
    settings { { "from_address" => "vendas@empresa.com.br", "from_name" => "Equipe de Vendas" } }

    trait :smtp_imap do
      provider { "smtp_imap" }
      settings do
        { "from_address" => "sdr@empresa.com.br", "from_name" => "SDR", "smtp_host" => "smtp.empresa.com.br",
          "smtp_port" => 587, "smtp_username" => "sdr@empresa.com.br", "imap_host" => "imap.empresa.com.br",
          "imap_port" => 993, "imap_username" => "sdr@empresa.com.br" }
      end
      credentials { { "smtp_password" => "senha-smtp", "imap_password" => "senha-imap" } }
    end

    trait :whatsapp do
      channel { "whatsapp" }
      provider { "whatsapp_cloud" }
      settings { { "phone_number_id" => "1098765", "waba_id" => "2098765", "display_phone" => "+55 11 4000-0000" } }
      credentials { { "access_token" => "EAAG-token", "app_secret" => "segredo-do-app" } }
    end

    trait :whatsapp_sandbox do
      channel { "whatsapp" }
      provider { "sandbox" }
      settings { { "display_phone" => "+55 11 4000-0000" } }
    end
  end
end
