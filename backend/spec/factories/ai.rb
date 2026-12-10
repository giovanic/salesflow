# Pedidos de IA: use dentro de `within_tenant(org) { ... }`.
FactoryBot.define do
  factory :ai_request do
    user
    feature { "lead_summary" }
    status { "succeeded" }
    provider { "sandbox" }
    model { "sandbox" }
    params { {} }
    result { { "resumo" => "Resumo", "pontos" => [], "temperatura" => "morno", "lacunas" => [] } }
  end
end
