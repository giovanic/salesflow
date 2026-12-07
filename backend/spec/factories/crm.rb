# Registros do CRM precisam de organização ativa: use dentro de `within_tenant(org) { ... }`.
FactoryBot.define do
  factory :company do
    sequence(:name) { |n| "Empresa #{n}" }
  end

  factory :contact do
    sequence(:name) { |n| "Contato #{n}" }
    sequence(:email) { |n| "contato#{n}@cliente.com.br" }
    legal_basis { "legitimate_interest" }
  end

  factory :lead do
    contact
    pipeline_stage { PipelineStage.entry }
  end

  factory :activity do
    kind { "note" }
    subject { "Anotação" }
  end
end

FactoryBot.define do
  factory :meeting do
    scheduled_at { 1.day.from_now.change(hour: 10) }
  end
end
