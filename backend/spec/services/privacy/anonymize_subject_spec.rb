require "rails_helper"

RSpec.describe Privacy::AnonymizeSubject do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:needles) { [ "Zuleica", "zuleica@pessoal.com.br", "antigo.zu@pessoal.com.br", "98888-7777", "988887777" ] }

  around { |example| Current.set(organization: org, user: owner) { within_tenant(org) { example.run } } }

  def lost_stage = PipelineStage.find_by!(kind: "lost")

  # Titular com tudo o que o sistema guarda sobre uma pessoa.
  def build_subject
    contact = create(:contact, name: "Zuleica Prado", email: "zuleica@pessoal.com.br", phone: "(11) 98888-7777",
      job_title: "Diretora Zuleica", linkedin_url: "https://linkedin.com/in/zuleica", notes: "Zuleica prefere manhã",
      source: "Indicação da Zuleica", company: create(:company))
    contact.replace_tags!([ "vip" ])
    Privacy::RecordConsent.call(contact: contact, channel: "whatsapp", status: "opted_in", source: "Zuleica autorizou")

    lost = create(:lead, contact: contact, owner: owner, notes: "Falar com Zuleica")
    lost.update!(pipeline_stage: lost_stage, lost_reason: "Zuleica mudou de emprego")
    lead = create(:lead, contact: contact, owner: owner, notes: "Zuleica voltou", estimated_value: 500)

    create(:activity, lead: lead, user: owner, subject: "Ligação para Zuleica", body: "Zuleica atendeu", kind: "call",
      outcome: "Atendeu")
    create(:activity, contact: contact, user: owner, subject: "Nota da Zuleica")
    create(:meeting, lead: lead, assigned_to: owner, booked_by: owner, location: "Casa da Zuleica", notes: "Levar proposta à Zuleica")

    conversation = Conversation.create!(contact: contact, lead: lead, channel: "email", subject: "Olá Zuleica", unread_count: 1,
      channel_account: create(:channel_account))
    shared = { contact: contact, lead: lead, channel: "email" }
    conversation.messages.create!(**shared, direction: "outbound", status: "sent", subject: "Olá Zuleica", body: "Oi, Zuleica",
      to_address: "zuleica@pessoal.com.br", from_address: "vendas@empresa.com.br", sent_at: Time.current)
    conversation.messages.create!(**shared, direction: "inbound", status: "received", body: "Aqui é a Zuleica",
      from_address: "Zuleica <antigo.zu@pessoal.com.br>")
    whatsapp = Conversation.create!(contact: contact, lead: lead, channel: "whatsapp")
    whatsapp.messages.create!(contact: contact, lead: lead, channel: "whatsapp", direction: "inbound", status: "received",
      body: "Zuleica aqui", from_address: "5511988887777", provider_message_id: "wamid.988887777")

    create(:ai_request, user: owner, lead: lead, result: { "resumo" => "Zuleica quer preço" }, feedback_comment: "Boa, Zuleica",
      input_digest: "abc")
    AuditLog.record!("lead.deleted", auditable: lead, changeset: { name: "Zuleica Prado" })
    Suppression.create!(channel: "email", address: "zuleica@pessoal.com.br", reason: "manual", notes: "Zuleica pediu")
    [ contact, lead, lost ]
  end

  # Nome, e-mail ou telefone em qualquer coluna de texto ou JSON das tabelas da organização. `privacy_requests` fica
  # de fora: é a prova do atendimento (art. 16, I) e tem retenção própria.
  def occurrences
    connection = ActiveRecord::Base.connection
    connection.tables.sort.flat_map do |table|
      columns = connection.columns(table)
      next [] if table == "privacy_requests" || columns.none? { |column| column.name == "organization_id" }

      columns.select { |column| column.sql_type_metadata.type.in?(%i[string text jsonb citext]) || column.array? }.flat_map do |column|
        needles.filter_map do |needle|
          pattern = connection.quote("%#{needle}%")
          found = connection.select_value("SELECT COUNT(*) FROM #{table} WHERE #{connection.quote_column_name(column.name)}::text ILIKE #{pattern}")
          "#{table}.#{column.name}: #{needle}" if found.positive?
        end
      end
    end
  end

  def report
    period = Analytics::Period.new(from: 1.week.ago.to_date, to: 1.week.from_now.to_date, time_zone: org.timezone)
    Analytics::Summary.call(period: period, audience: Analytics::Audience.new(context: auth_context(owner, org)))
  end

  it "tira o titular de todas as tabelas e mantém os números" do
    contact, lead, lost = build_subject
    expect(occurrences.size).to be > 15
    before = report
    stages = [ lead, lost ].map(&:pipeline_stage_id)

    counts = described_class.call(contacts: [ contact ])

    expect(occurrences).to eq([])
    after = report
    expect(after.except(:lost_reasons)).to eq(before.except(:lost_reasons))
    expect(after[:lost_reasons]).to eq([ { reason: "[removido]", count: 1 } ])
    expect([ lead, lost ].map { |record| record.reload.pipeline_stage_id }).to eq(stages)
    expect(counts).to include(contacts: 1, leads: 2, activities: 2, meetings: 1, conversations: 2, messages: 3, ai_requests: 1)
    expect(contact.reload).to be_anonymized
    expect(contact.name).to eq("Titular removido ##{contact.id.first(6)}")
    expect(contact.tags).to be_empty
    expect(lead.reload.activities.sole.outcome).to eq("Atendeu")
    expect(Conversation.pluck(:status, :unread_count).uniq).to eq([ [ "closed", 0 ] ])
  end

  it "mantém o motivo de descarte que outro lead também usa" do
    contact, = build_subject
    Lead.find_by!(contact: contact, lost_reason: "Zuleica mudou de emprego").then do |lead|
      lead.update_column(:lost_reason, "Sem orçamento")
      HistoryEvent.where(subject: lead, action: "stage_changed").update_all("changeset = jsonb_set(changeset, '{lost_reason}', '\"Sem orçamento\"')")
    end
    other = create(:lead, owner: owner)
    other.update!(pipeline_stage: lost_stage, lost_reason: "Sem orçamento")

    described_class.call(contacts: [ contact ])

    expect(report[:lost_reasons]).to eq([ { reason: "Sem orçamento", count: 2 } ])
  end

  it "continua bloqueando os endereços, inclusive os das mensagens, sem guardá-los" do
    contact, = build_subject
    described_class.call(contacts: [ contact ])

    expect(Suppression.suppressed?("email", "zuleica@pessoal.com.br")).to be(true)
    expect(Suppression.suppressed?("email", "antigo.zu@pessoal.com.br")).to be(true)
    expect(Suppression.suppressed?("whatsapp", "+5511988887777")).to be(true)
    expect(Suppression.suppressed?("phone", "+5511988887777")).to be(true)
    expect(Suppression.suppressed?("email", "vendas@empresa.com.br")).to be(false)
    expect(Suppression.pluck(:address).compact).to be_empty
    expect(Suppression.group(:reason).count).to eq("manual" => 1, "erasure" => 3)
  end

  it "sem pedido do titular (retenção), mantém só os bloqueios que já existiam" do
    contact, = build_subject
    described_class.call(contacts: [ contact ], block: false)

    expect(Suppression.suppressed?("email", "zuleica@pessoal.com.br")).to be(true)
    expect(Suppression.suppressed?("whatsapp", "+5511988887777")).to be(false)
    expect(Suppression.sole.address).to be_nil
    expect(occurrences).to eq([])
  end

  it "apaga o relatório de acesso já gerado para o contato" do
    contact, = build_subject
    request = create(:privacy_request, contact_ids: [ contact.id ], identity_verified_at: Time.current)
    Privacy::AccessReportJob.perform_now(org.id, request.id)
    expect(request.reload).to be_report_available

    described_class.call(contacts: [ contact ])

    expect(request.reload.report_html).not_to be_attached
    expect(request.report_json).not_to be_attached
  end

  it "na segunda vez não faz nada" do
    contact, = build_subject
    described_class.call(contacts: [ contact ])
    expect(described_class.call(contacts: [ contact ]).values).to all(eq(0))
  end

  it "cobre os dois contatos do mesmo titular e não toca nos outros" do
    contact, = build_subject
    second = create(:contact, name: "Zuleica P.", email: nil, phone: "11 98888-7777")
    other = create(:contact, name: "Marcos", email: "marcos@x.com.br", notes: "Fica")

    expect(described_class.call(contacts: [ contact, second ])[:contacts]).to eq(2)
    expect(occurrences).to eq([])
    expect(other.reload).to have_attributes(name: "Marcos", email: "marcos@x.com.br", notes: "Fica", anonymized_at: nil)
  end

  it "para a cadência com o motivo privacy e cancela o que está na fila" do
    contact, lead = build_subject
    cadence = Cadence.create!(name: "C", status: "active")
    campaign = Campaign.create!(name: "P", cadence: cadence, status: "running")
    enrollment = campaign.enrollments.create!(cadence: cadence, lead: lead, contact: contact)
    queued = Conversation.find_by!(channel: "email").messages.create!(contact: contact, channel: "email", direction: "outbound",
      status: "queued", to_address: "zuleica@pessoal.com.br", body: "Oi")

    described_class.call(contacts: [ contact ])

    expect(enrollment.reload).to have_attributes(status: "stopped", stop_reason: "privacy", next_run_at: nil)
    expect(queued.reload.status).to eq("canceled")
  end

  it "mensagem que chega na thread antiga não grava nada no contato anonimizado" do
    contact, = build_subject
    sent = Message.find_by!(direction: "outbound")
    sent.update_column(:email_message_id, "<1@empresa>")
    described_class.call(contacts: [ contact ])

    result = Messaging::RecordInbound.call(account: sent.channel_account || ChannelAccount.first, channel: "email",
      from_address: "zuleica@pessoal.com.br", body: "Zuleica de novo", external_id: "<2@x>", in_reply_to: "<1@empresa>",
      received_at: Time.current)
    expect(result).to be_nil
    expect(occurrences).to eq([])
  end

  it "o contato anonimizado fica fora de campanha, exportação e de novos leads" do
    contact, lead = build_subject
    described_class.call(contacts: [ contact ])

    expect(build(:lead, contact: contact.reload)).not_to be_valid
    export = DataExport.create!(resource: "contacts", user: owner)
    expect(Exports::Generate.call(export: export, context: auth_context(owner, org))).to eq(0)
    cadence = Cadence.create!(name: "C", status: "active")
    campaign = Campaign.create!(name: "P", cadence: cadence, status: "running")
    result = Campaigns::AddLeads.call(campaign: campaign, lead_ids: [ lead.id ], scope: Lead.all, dry_run: true)
    expect(result).to eq(added: 0, skipped: { "no_contact" => [ lead.id ] })
  end
end
