# Dados de desenvolvimento. Idempotente: pode rodar várias vezes.
# `return` e não `abort`: o `db:prepare` da primeira implantação chama este arquivo num banco recém-criado.
if Rails.env.production? || Rails.env.staging?
  puts "Seeds de desenvolvimento não rodam em produção"
  return
end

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

# Comunicações de exemplo (Sprint 4): contas sandbox, 2 cadências, 2 campanhas com 80 inscrições em situações
# variadas, conversas (algumas não lidas) e supressões. Gravado direto nas tabelas, sem rodar o motor: nada é
# enviado ao subir os seeds; os passos pendentes vencem nos próximos dias.
ActsAsTenant.with_tenant(organization) do
  next if ChannelAccount.exists?

  random = Random.new(4)
  now = Time.current
  manager = User.find_by!(email: "gestor@salesflow.dev")
  email_account = ChannelAccount.create!(channel: "email", provider: "sandbox", name: "Caixa comercial (sandbox)",
    default: true, settings: { "from_address" => "vendas@demo-vendas.dev", "from_name" => "Demo Vendas",
                               "signature" => "Equipe Demo Vendas" })
  whatsapp_account = ChannelAccount.create!(channel: "whatsapp", provider: "sandbox", name: "WhatsApp (sandbox)",
    default: true, settings: { "display_phone" => "+55 11 4000-0000", "templates" => Channels::Sandbox::TEMPLATES })
  accounts = { "email" => email_account, "whatsapp" => whatsapp_account }

  outbound = Cadence.create!(name: "Outbound frio — 4 toques", status: "active", created_by: manager,
    description: "E-mail, WhatsApp, ligação e e-mail de retomada no mesmo fio.")
  [
    { kind: "email", wait_minutes: 0, subject: "Uma ideia para a {{empresa.nome}}",
      body: "Olá {{contato.primeiro_nome}},\n\nposso te mostrar em 15 minutos como reduzir o tempo de prospecção?\n\n{{remetente.assinatura}}" },
    { kind: "whatsapp", wait_minutes: 2 * 1440, template_name: "primeiro_contato", template_language: "pt_BR",
      template_params: [ "{{contato.primeiro_nome}}", "{{remetente.nome}}" ] },
    { kind: "call", wait_minutes: 3 * 1440, body: "Apresentar-se, citar o e-mail e propor uma conversa de 15 minutos." },
    { kind: "email", wait_minutes: 4 * 1440, reply_in_thread: true,
      body: "Oi {{contato.primeiro_nome}}, voltando ao assunto: faz sentido conversarmos esta semana?" }
  ].each.with_index(1) { |attributes, position| outbound.steps.create!(attributes.merge(position: position)) }

  reengage = Cadence.create!(name: "Reengajamento de perdidos", status: "draft", created_by: manager)
  reengage.steps.create!(position: 1, kind: "email", subject: "Muita coisa mudou por aqui",
    body: "Olá {{contato.primeiro_nome}}, lançamos novidades que resolvem o que ficou pendente. Posso te mostrar?")
  reengage.steps.create!(position: 2, kind: "task", wait_minutes: 5 * 1440, subject: "Revisar se houve resposta")

  steps = outbound.steps.order(:position).to_a
  leads = Lead.joins(:pipeline_stage).where(pipeline_stages: { kind: "open" }).where.not(contact_id: nil)
    .includes(:contact).order(:created_at).limit(80).to_a
  march = Campaign.create!(name: "Evento de março", cadence: outbound, status: "running", owner: manager,
    created_by: manager, started_at: now - 20.days, description: "Leads que visitaram o estande.")
  april = Campaign.create!(name: "Webinar de abril", cadence: outbound, status: "draft", owner: manager,
    created_by: manager, description: "Começa depois da revisão do texto.")

  # Situação de cada inscrição da campanha em andamento: [status, motivo, passos executados].
  plan = Array.new(25) { [ "active", nil, random.rand(1..3) ] } + Array.new(14) { [ "stopped", "replied", random.rand(1..3) ] } +
    Array.new(5) { [ "stopped", "meeting_booked", 2 ] } + Array.new(4) { [ "stopped", "opted_out", 1 ] } +
    Array.new(3) { [ "stopped", "bounced", 1 ] } + Array.new(2) { [ "paused", nil, 2 ] } + Array.new(7) { [ "completed", nil, 4 ] }

  leads.first(plan.size).zip(plan).each do |lead, (status, reason, ran)|
    contact = lead.contact
    enrolled_at = now - random.rand(10..20).days
    if steps.first(ran).any? { _1.kind == "whatsapp" }
      contact.update!(phone: format("+55119%08d", random.rand(10**8)))
      ContactConsent.create!(contact: contact, channel: "whatsapp", status: "opted_in", source: "Formulário do evento",
        recorded_at: enrolled_at)
    end
    enrollment = CadenceEnrollment.create!(campaign: march, cadence: outbound, lead: lead, contact: contact, status: status,
      stop_reason: reason, current_position: ran, enrolled_by: manager, created_at: enrolled_at,
      next_run_at: (now + random.rand(1..72).hours if status == "active"),
      stopped_at: (now - random.rand(1..5).days if status == "stopped"),
      completed_at: (now - random.rand(1..3).days if status == "completed"))

    elapsed = 0
    steps.first(ran).each do |step|
      elapsed += step.wait_minutes
      at = [ enrolled_at + elapsed.minutes, now - 1.hour ].min
      run = CadenceStepRun.create!(enrollment: enrollment, step: step, status: "done", ran_at: at)
      next unless step.kind.in?(CadenceStep::MESSAGE_KINDS)

      channel = step.kind
      conversation = Conversation.find_or_create_by!(contact: contact, channel: channel) do |record|
        record.lead = lead
        record.channel_account = accounts[channel]
        record.subject = ("Uma ideia para a #{lead.company&.name || 'sua empresa'}" if channel == "email")
      end
      bounced = reason == "bounced"
      message = Message.create!(conversation: conversation, contact: contact, lead: lead, channel_account: accounts[channel],
        step_run_id: run.id, direction: "outbound", channel: channel, status: bounced ? "bounced" : %w[delivered read sent][random.rand(3)],
        subject: conversation.subject, template_name: step.template_name, to_address: channel == "email" ? contact.email : contact.phone,
        body: channel == "email" ? "Olá #{contact.name.split.first}, posso te mostrar em 15 minutos como reduzir o tempo de prospecção?" : nil,
        error_message: ("550 5.1.1 Caixa inexistente" if bounced), sent_at: at, created_at: at)
      run.update!(message_id: message.id)
      conversation.update!(last_message_at: at)
      Suppression.create!(channel: "email", address: contact.email.downcase, reason: "bounced", source_message_id: message.id) if bounced
    end

    case reason
    when "replied"
      conversation = Conversation.find_by!(contact: contact, channel: "email")
      at = enrollment.stopped_at
      Message.create!(conversation: conversation, contact: contact, lead: lead, channel_account: email_account,
        direction: "inbound", channel: "email", status: "received", subject: "Re: #{conversation.subject}",
        body: [ "Tenho interesse, podemos falar na quinta?", "Agora não, me procure no próximo trimestre.",
                "Pode me mandar uma apresentação?" ][random.rand(3)],
        from_address: contact.email, received_at: at, created_at: at)
      conversation.update!(last_message_at: at, last_inbound_at: at, unread_count: random.rand(0..1))
    when "opted_out"
      Suppression.create!(channel: "email", address: contact.email.downcase, reason: "unsubscribed")
      ContactConsent.create!(contact: contact, channel: "email", status: "opted_out", source: "Link de descadastro",
        recorded_at: enrollment.stopped_at)
    end
  end

  leads.drop(plan.size).each do |lead|
    CadenceEnrollment.create!(campaign: april, cadence: outbound, lead: lead, contact: lead.contact, enrolled_by: manager)
  end

  Suppression.create!(channel: "email", address: "nao-envie@exemplo-seed.com.br", reason: "manual", created_by: manager,
    notes: "Pediu por telefone para não receber e-mails")
  Suppression.create!(channel: "whatsapp", address: "+5511999990000", reason: "whatsapp_opt_out")
end

# AI Copilot de exemplo (Sprint 5): IA ligada e uns 150 pedidos dos 30 últimos dias, de 15 pessoas e dos 8 recursos,
# com feedback e uso em parte deles, para ver as telas de consumo no volume real. Os resultados saem do sandbox
# (Llm::Sandbox), executados aqui mesmo: nada vai para a fila nem para o provedor.
ActsAsTenant.with_tenant(organization) do
  next if AiRequest.exists?

  manager = User.find_by!(email: "gestor@salesflow.dev")
  settings = Ai::Settings.new(organization)
  settings.update!({ enabled: true, accept_terms: true }, actor: User.find_by!(email: "owner@salesflow.dev")) unless settings.enabled?

  random = Random.new(5)
  now = Time.current
  sdrs = User.where(id: Lead.where.not(owner_id: nil).select(:owner_id)).to_a
  executives = User.where(id: Meeting.select(:assigned_to_id)).to_a
  people = (sdrs.first(11) + executives.first(3) + [ manager ]).uniq
  cadence = Cadence.first
  comments = [ "Faltou citar a última reunião", "Tom formal demais", "Sugestão genérica", nil ]
  succeeded = 0
  attempts = 0

  while succeeded < 150 && attempts < 400
    attempts += 1
    user = people[attempts % people.size]
    lead = Lead.where(owner: user).order(:created_at).offset(random.rand(10)).first
    feature, record = if user == manager
      [ [ "team_insights", nil ], [ "cadence_step_draft", cadence ] ][random.rand(2)]
    elsif executives.include?(user)
      [ "meeting_prep", Meeting.where(assigned_to: user).order(:scheduled_at).offset(random.rand(5)).first ]
    else
      conversation = Conversation.where(lead_id: Lead.where(owner: user).select(:id), channel: "email").first
      options = %w[lead_summary next_action qualification]
      options += %w[conversation_analysis reply_draft] if conversation
      key = options[random.rand(options.size)]
      [ key, %w[conversation_analysis reply_draft].include?(key) ? conversation : lead ]
    end
    feature_class = Ai::Features.fetch(feature)
    next if feature_class.subject && record.nil?

    at = now - random.rand(30).days - random.rand(9).hours
    params = feature == "team_insights" ? { "from" => (at.to_date - 29).iso8601, "to" => at.to_date.iso8601 } : {}
    request = travel_to_seed(at) do
      attributes = { user: user, feature: feature, params: params, provider: "sandbox", model: "sandbox", input_digest: SecureRandom.hex(32) }
      attributes[feature_class.subject_column] = record.id if record
      created = AiRequest.create!(attributes)
      Ai::RunRequest.call(created)
    end
    next request.destroy! unless request.succeeded?

    succeeded += 1
    # O sandbox não cobra; aqui o pedido custa como no modelo padrão, para o consumo ter números.
    request.update_columns(cost_micros: Ai::Config.micros(model: Ai::Config.anthropic_model,
      input_tokens: request.input_tokens, output_tokens: request.output_tokens))
    if random.rand < 0.6
      rating = random.rand < 0.75 ? "useful" : "not_useful"
      request.update_columns(feedback: rating, feedback_at: at + 5.minutes,
        feedback_comment: rating == "not_useful" ? comments[random.rand(comments.size)] : nil)
    end
    request.update_columns(applied_at: at + 10.minutes, applied_action: feature) if random.rand < 0.4
  end
end

# Privacidade de exemplo (Sprint 7): seis solicitações em situações variadas (uma atrasada, uma com o titular já
# anonimizado) e dois incidentes, um deles de risco relevante ainda sem comunicação.
ActsAsTenant.with_tenant(organization) do
  next if PrivacyRequest.exists?

  contacts = Contact.identified.where(source: "Seed").where.not(email: nil).order(:created_at, :id).last(5)
  now = Time.current
  Current.set(user: User.find_by!(email: "admin@salesflow.dev")) do
    request = lambda do |kind, contact, days_ago, via: "email", identity: true|
      travel_to_seed(now - days_ago.days) do
        created = Privacy::SaveRequest.create(kind: kind, subject_name: contact&.name || "Paulo Sem Cadastro",
          subject_email: contact&.email || "paulo@exemplo-seed.com.br", received_at: Time.current, received_via: via)
        Privacy::SaveRequest.verify_identity(created) if identity
        Privacy::SaveRequest.select_contacts(created, [ contact.id ]) if identity && contact
        created
      end
    end

    request.call("access", contacts[0], 2, identity: false)
    request.call("deletion", contacts[1], 5, via: "form")
    request.call("correction", contacts[2], 20, via: "phone")
    request.call("information", contacts[3], 11)
    Privacy::SaveRequest.reject(request.call("access", nil, 30, identity: false), reason: "Identidade não confirmada")
    erased = request.call("deletion", contacts[4], 25)
    Privacy::SaveRequest.anonymize(erased, confirmation: contacts[4].name)
    Privacy::SaveRequest.complete(erased, response: "Dados apagados e endereço bloqueado para novos contatos.")

    Privacy::SaveIncident.call(incident: PrivacyIncident.new, attributes: {
      title: "Planilha de leads enviada ao destinatário errado", detected_at: now - 1.day, occurred_at: now - 2.days,
      description: "Um e-mail com a exportação de leads foi enviado para um endereço de fora da empresa.",
      data_categories: %w[identification contact], affected_subjects: 120, risk_level: "relevant", status: "contained",
      containment: "Pedimos a exclusão da mensagem e revisamos quem pode exportar."
    })
    Privacy::SaveIncident.call(incident: PrivacyIncident.new, attributes: {
      title: "Notebook extraviado, com disco criptografado", detected_at: now - 40.days,
      description: "Notebook de um vendedor perdido no transporte. O disco é criptografado e a sessão foi encerrada.",
      data_categories: %w[other], affected_subjects: 0, risk_level: "low", status: "closed",
      containment: "Senha trocada e acesso revogado no mesmo dia."
    })
  end
end

# Segunda organização para conferir o isolamento na interface.
other_owner = seed_user("Otto Outra Empresa", "owner@outra.dev")
Organization.find_by(slug: "outra-empresa") ||
  Organizations::Create.call(user: other_owner, attributes: { name: "Outra Empresa" })

puts "Seeds ok. Login: owner@salesflow.dev / #{PASSWORD} (também admin@, gestor@, sdr@, ae@, leitor@salesflow.dev)"
