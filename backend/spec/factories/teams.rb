# Equipes precisam de organização ativa: use dentro de `within_tenant(org) { ... }`.
FactoryBot.define do
  factory :team do
    sequence(:name) { |n| "Equipe #{n}" }
  end
end
