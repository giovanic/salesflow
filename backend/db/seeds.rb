# Dados de desenvolvimento. Idempotente: pode rodar várias vezes.
abort "Seeds de desenvolvimento não rodam em produção" if Rails.env.production? || Rails.env.staging?

PASSWORD = "salesflow-dev-123".freeze

def seed_user(name, email)
  User.find_or_create_by!(email: email) do |user|
    user.name = name
    user.password = PASSWORD
  end
end

owner = seed_user("Olívia Proprietária", "owner@salesflow.dev")
organization = Organization.find_by(slug: "demo-vendas") ||
  Organizations::Create.call(user: owner, attributes: { name: "Demo Vendas", segment: "software", company_size: "11-50" })
organization.update!(onboarding_completed_at: Time.current) unless organization.onboarding_completed?

{
  "admin" => [ "Ana Admin", "admin@salesflow.dev" ],
  "sales_manager" => [ "Gustavo Gestor", "gestor@salesflow.dev" ],
  "sdr" => [ "Sofia SDR", "sdr@salesflow.dev" ],
  "account_executive" => [ "Eduardo Executivo", "ae@salesflow.dev" ],
  "viewer" => [ "Lia Leitora", "leitor@salesflow.dev" ]
}.each do |role_key, (name, email)|
  user = seed_user(name, email)
  ActsAsTenant.with_tenant(organization) do
    Membership.find_or_create_by!(user: user) { |m| m.role = Role.find_by!(key: role_key) }
  end
end

# Segunda organização para conferir o isolamento na interface.
other_owner = seed_user("Otto Outra Empresa", "owner@outra.dev")
Organization.find_by(slug: "outra-empresa") ||
  Organizations::Create.call(user: other_owner, attributes: { name: "Outra Empresa" })

puts "Seeds ok. Login: owner@salesflow.dev / #{PASSWORD} (também admin@, gestor@, sdr@, ae@, leitor@salesflow.dev)"
