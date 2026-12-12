require "rails_helper"

RSpec.describe Privacy::Retention::Rules do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let!(:other) { create_organization(owner: create(:user)) }

  def configure(**settings) = org.update!(settings: { "retention" => settings.stringify_keys })

  # Prévia e execução com as mesmas contagens, e nada a fazer na segunda vez.
  def run_rules
    within_tenant(org) do
      preview = described_class.new(org).preview
      result = described_class.new(org).run
      expect(result).to eq(preview)
      expect(described_class.new(org).run.values).to all(eq(0))
      result
    end
  end

  def build_expired_and_fresh(organization)
    within_tenant(organization) do
      account = create(:channel_account, :whatsapp)
      [ 31, 29 ].each do |days|
        WebhookEvent.create!(channel_account: account, provider: "whatsapp_cloud", external_id: "e#{days}", event_type: "message",
          payload: { "text" => "oi" }, received_at: days.days.ago, status: "processed")
        import = DataImport.create!(kind: "contacts", filename: "c.csv", status: "completed", finished_at: days.days.ago,
          row_errors: [ { line: 1, messages: [ "erro" ] } ])
        import.file.attach(io: StringIO.new("nome;email"), filename: "c.csv", content_type: "text/csv")
      end
      [ 91, 89 ].each do |days|
        Invitation.create!(email: "c#{days}@x.com.br", role: Role.find_by!(key: "sdr"), revoked_at: days.days.ago)
        create(:ai_request, user: owner, created_at: days.days.ago, feedback: "useful", feedback_comment: "bom", input_digest: "d#{days}")
      end
      [ 5.years + 1.day, 5.years - 1.day ].each do |age|
        AuditLog.record!("test.old", organization: organization).update_columns(created_at: age.ago)
        create(:privacy_request, received_at: age.ago, status: "completed", completed_at: age.ago)
        create(:privacy_incident, detected_at: age.ago, status: "closed", closed_at: age.ago)
      end
    end
  end

  it "aplica os prazos fixos só ao que venceu, e só na própria organização" do
    build_expired_and_fresh(org)
    build_expired_and_fresh(other)

    expect(run_rules).to include(webhook_payloads: 1, import_files: 1, invitations: 1, audit_logs: 1, closed_records: 2,
      ai_results: 1, message_bodies: 0, inactive_contacts: 0)

    within_tenant(org) do
      expect(WebhookEvent.order(:received_at).pluck(:payload)).to eq([ {}, { "text" => "oi" } ])
      expect(DataImport.order(:finished_at).map { |import| [ import.file.attached?, import.row_errors.size ] }).to eq([ [ false, 0 ], [ true, 1 ] ])
      expect(Invitation.order(:revoked_at).pluck(:email)).to eq([ nil, "c89@x.com.br" ])
      expect(AiRequest.order(:created_at).map { |request| [ request.result.nil?, request.feedback_comment, request.feedback ] })
        .to eq([ [ true, nil, "useful" ], [ false, "bom", "useful" ] ])
      expect([ PrivacyRequest.count, PrivacyIncident.count ]).to eq([ 1, 1 ])
    end
    within_tenant(other) do
      expect(described_class.new(other).preview).to include(webhook_payloads: 1, import_files: 1, invitations: 1, audit_logs: 1,
        closed_records: 2, ai_results: 1)
    end
  end

  it "apaga o relatório de acesso vencido e mantém o que ainda vale" do
    within_tenant(org) do
      contact = create(:contact)
      2.times { create(:privacy_request, identity_verified_at: Time.current, contact_ids: [ contact.id ]) }
      PrivacyRequest.find_each { |request| Privacy::AccessReportJob.perform_now(org.id, request.id) }
      PrivacyRequest.first.update!(report_expires_at: 1.minute.ago)
    end

    expect(run_rules).to include(access_reports: 1)
    expect(within_tenant(org) { PrivacyRequest.all.count(&:report_available?) }).to eq(1)
  end

  it "apaga o texto só de conversas encerradas e paradas, quando ligado" do
    within_tenant(org) do
      { "closed" => 7, "open" => 7, "outra" => 5 }.each do |status, months|
        contact = create(:contact)
        conversation = Conversation.create!(contact: contact, channel: "email", status: status == "outra" ? "closed" : status,
          last_message_at: months.months.ago)
        conversation.messages.create!(contact: contact, channel: "email", direction: "inbound", status: "received", body: "Texto #{status}",
          subject: "Assunto", created_at: months.months.ago)
      end
    end
    expect(within_tenant(org) { described_class.new(org).preview[:message_bodies] }).to eq(0)

    configure(message_bodies_months: 6)
    expect(run_rules).to include(message_bodies: 1)
    expect(within_tenant(org) { Message.pluck(:body) }).to contain_exactly("[removido]", "Texto open", "Texto outra")
  end

  describe "contatos parados" do
    def contact_at(age, **attrs)
      create(:contact, **attrs).tap { |contact| contact.update_columns(created_at: age.ago, updated_at: age.ago) }
    end

    it "não mexe em nada desligado" do
      within_tenant(org) { contact_at(3.years) }
      expect(run_rules).to include(inactive_contacts: 0)
    end

    it "anonimiza só quem está parado há mais que o prazo, sem bloquear o endereço" do
      idle, kept = within_tenant(org) do
        lost = PipelineStage.find_by!(kind: "lost")
        idle = contact_at(13.months)
        create(:lead, contact: idle).update_columns(pipeline_stage_id: lost.id, stage_changed_at: 13.months.ago)

        open_lead = contact_at(13.months)
        create(:lead, contact: open_lead)
        with_activity = contact_at(13.months)
        create(:activity, contact: with_activity)
        with_message = contact_at(13.months)
        Conversation.create!(contact: with_message, channel: "email").messages.create!(contact: with_message, channel: "email",
          direction: "inbound", status: "received", body: "Oi")
        with_meeting = contact_at(13.months)
        lead = create(:lead, contact: with_meeting)
        create(:meeting, lead: lead, assigned_to: owner)
        lead.update_columns(pipeline_stage_id: lost.id, stage_changed_at: 13.months.ago)
        in_request = contact_at(13.months)
        create(:privacy_request, contact_ids: [ in_request.id ])
        customer = contact_at(13.months, legal_basis: "contract")
        recent = contact_at(11.months)
        [ idle, [ open_lead, with_activity, with_message, with_meeting, in_request, customer, recent ] ]
      end
      foreign = within_tenant(other) { contact_at(13.months) }
      address = idle.email
      configure(inactive_contacts_months: 12)

      expect(run_rules).to include(inactive_contacts: 1)

      within_tenant(org) do
        expect(idle.reload).to be_anonymized
        expect(kept.map(&:reload)).to all(have_attributes(anonymized_at: nil))
        expect(Suppression.suppressed?("email", address)).to be(false)
      end
      expect(within_tenant(other) { foreign.reload }).not_to be_anonymized
    end
  end
end
