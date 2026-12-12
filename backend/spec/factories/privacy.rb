# Solicitações de titulares (LGPD): crie dentro de `within_tenant(org) { ... }`.
FactoryBot.define do
  factory :privacy_request do
    kind { "access" }
    subject_name { "Ana Titular" }
    subject_email { "ana.titular@exemplo.com.br" }
    received_at { Time.current }
    received_via { "email" }
  end

  factory :privacy_incident do
    title { "E-mail enviado à lista errada" }
    detected_at { Time.current }
    description { "Planilha com contatos enviada a um cliente." }
  end
end
