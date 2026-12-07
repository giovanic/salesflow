# Dados de desenvolvimento. Idempotente: pode rodar várias vezes.
abort "Seeds de desenvolvimento não rodam em produção" if Rails.env.production? || Rails.env.staging?

PASSWORD = "salesflow-dev-123".freeze

require "active_support/testing/time_helpers"
include ActiveSupport::Testing::TimeHelpers

# Grava como se fosse em `time` (histórico e indicadores ficam espalhados no tempo).
def travel_to_seed(time, &) = travel_to(time, &)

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

# Operação SDR de exemplo (Sprint 3): 3 equipes, 15 pessoas, 200 leads, atividades, 60 reuniões e metas
# do mês, para ver as telas de equipe, reuniões e relatórios no volume real.
ActsAsTenant.with_tenant(organization) do
  next if Team.exists?

  random = Random.new(42)
  manager = User.find_by!(email: "gestor@salesflow.dev")
  sdr_role = Role.find_by!(key: "sdr")
  ae_role = Role.find_by!(key: "account_executive")
  sdrs = [ User.find_by!(email: "sdr@salesflow.dev") ] +
    %w[Bruno Carla Diego Elisa Fábio Giovana Heitor Íris Júlio Karen Lucas].map do |name|
      seed_user("#{name} SDR", "#{I18n.transliterate(name).downcase}.sdr@salesflow.dev").tap do |user|
        Membership.find_or_create_by!(user: user) { |m| m.role = sdr_role }
      end
    end
  executives = [ User.find_by!(email: "ae@salesflow.dev") ] + %w[Marina Nelson].map do |name|
    seed_user("#{name} Executivo(a)", "#{name.downcase}.ae@salesflow.dev").tap do |user|
      Membership.find_or_create_by!(user: user) { |m| m.role = ae_role }
    end
  end

  Current.set(user: manager) do
    teams = [ [ "SDR Sul", sdrs[0, 5] ], [ "SDR Norte", sdrs[5, 4] ], [ "Inbound", sdrs[9, 3] ] ].map do |name, members|
      Teams::Save.call(team: Team.new, attributes: { name: name, manager_id: manager.id, auto_assign: name == "SDR Sul",
        default: name == "SDR Sul", members: members.map { { user_id: _1.id, receives_leads: _1 != members.last } } })
    end

    stages = PipelineStage.ordered.to_a
    now = Time.current
    200.times do |index|
      owner = sdrs[index % sdrs.size]
      created = now - random.rand(0..50).days
      lead = travel_to_seed(created) do
        contact = Contact.create!(name: "Lead #{index + 1}", email: "lead#{index + 1}@exemplo-seed.com.br",
          legal_basis: "legitimate_interest", source: "Seed")
        Lead.create!(contact: contact, pipeline_stage: stages.first, owner: owner, source: "Seed",
          estimated_value: random.rand(1..40) * 1000, created_by: manager)
      end
      stage = stages[random.rand(stages.size)]
      if stage != stages.first
        travel_to_seed(created + random.rand(1..5).days) do
          lead.update!(pipeline_stage: stage, lost_reason: (stage.lost? ? [ "Sem orçamento", "Sem fit", "Concorrente" ][index % 3] : nil))
        end
      end
      random.rand(0..4).times do
        occurred = [ created + random.rand(0..20).days, now ].min
        Activity.create!(lead: lead, kind: %w[call call email whatsapp note][random.rand(5)], subject: "Contato",
          user: owner, occurred_at: occurred)
      end
      next unless index < 60

      scheduled = now.beginning_of_day + random.rand(-25..10).days + random.rand(9..17).hours
      status = if scheduled > now then "scheduled"
      else %w[held held held no_show canceled][random.rand(5)]
      end
      meeting = travel_to_seed([ scheduled - 3.days, now ].min) do
        Meeting.create!(lead: lead, booked_by: owner, assigned_to: executives[index % executives.size], created_by: owner,
          scheduled_at: scheduled, location: "https://meet.exemplo.com/#{index}")
      end
      next if status == "scheduled"

      meeting.update!(status: status, outcome: (status == "held" ? "Pediu proposta" : nil),
        canceled_reason: (status == "canceled" ? "Lead remarcou" : nil))
    end

    month = now.to_date.beginning_of_month
    sdrs.each { Goal.create!(metric: "meetings_held", period: "month", starts_on: month, target: 4, user: _1) }
    sdrs.each { Goal.create!(metric: "calls", period: "month", starts_on: month, target: 15, user: _1) }
    teams.each { Goal.create!(metric: "meetings_held", period: "month", starts_on: month, target: 15, team: _1) }
  end
end

# Segunda organização para conferir o isolamento na interface.
other_owner = seed_user("Otto Outra Empresa", "owner@outra.dev")
Organization.find_by(slug: "outra-empresa") ||
  Organizations::Create.call(user: other_owner, attributes: { name: "Outra Empresa" })

puts "Seeds ok. Login: owner@salesflow.dev / #{PASSWORD} (também admin@, gestor@, sdr@, ae@, leitor@salesflow.dev)"
