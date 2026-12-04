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

# CRM de exemplo (Sprint 2): empresas, contatos e leads espalhados pelo pipeline.
ActsAsTenant.with_tenant(organization) do
  next if Company.exists?

  sdr = User.find_by!(email: "sdr@salesflow.dev")
  manager = User.find_by!(email: "gestor@salesflow.dev")
  Current.set(user: manager) do
    stages = PipelineStage.ordered.to_a
    [
      [ "Alfa Sistemas", "alfa.com.br", "SC", "Florianópolis", "software", %w[SaaS Enterprise] ],
      [ "Beta Logística", "betalog.com.br", "SP", "Campinas", "logística", %w[Outbound] ],
      [ "Gama Saúde", "gamasaude.com.br", "PR", "Curitiba", "saúde", %w[Inbound] ],
      [ "Delta Educação", "deltaedu.com.br", "RS", "Porto Alegre", "educação", [] ],
      [ "Ômega Varejo", "omegavarejo.com.br", "RJ", "Rio de Janeiro", "varejo", %w[Outbound] ]
    ].each_with_index do |(name, domain, state, city, segment, tags), index|
      company = Crm::SaveCompany.call(record: Company.new, attributes: {
        name: name, domain: domain, state: state, city: city, segment: segment, size: Company::SIZES[index % 5],
        source: "Seed", tags: tags
      })
      first_name = %w[Ana Bruno Carla Diego Elisa][index]
      contact = Crm::SaveContact.call(record: Contact.new, attributes: {
        name: "#{first_name} #{name.split.first}", email: "#{first_name.downcase}@#{domain}", job_title: "Diretor(a)",
        company_id: company.id, legal_basis: "legitimate_interest", source: "Seed"
      })
      stage = stages[index]
      lead = Lead.create!(contact: contact, company: company, pipeline_stage: stage, owner: index.even? ? sdr : manager,
        source: "Seed", estimated_value: (index + 1) * 5000, created_by: manager,
        lost_reason: (stage.lost? ? "Sem orçamento" : nil))
      Activity.create!(lead: lead, kind: "call", subject: "Primeiro contato", outcome: "Atendeu", user: lead.owner)
    end
  end
end

# Segunda organização para conferir o isolamento na interface.
other_owner = seed_user("Otto Outra Empresa", "owner@outra.dev")
Organization.find_by(slug: "outra-empresa") ||
  Organizations::Create.call(user: other_owner, attributes: { name: "Outra Empresa" })

puts "Seeds ok. Login: owner@salesflow.dev / #{PASSWORD} (também admin@, gestor@, sdr@, ae@, leitor@salesflow.dev)"
