FactoryBot.define do
  factory :user do
    sequence(:name) { |n| "Pessoa #{n}" }
    sequence(:email) { |n| "pessoa#{n}@exemplo.com.br" }
    password { "senha-segura-123" }
  end
end
