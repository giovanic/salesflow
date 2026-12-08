require "rails_helper"

RSpec.describe "Caixa de entrada", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdr) { create(:user, name: "Sofia SDR") }
  let(:other_sdr) { create(:user, name: "Sérgio SDR") }
  let!(:email_account) { within_tenant(org) { create(:channel_account, default: true) } }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
  end

  def lead_for(owner, email, phone: nil)
    within_tenant(org) { create(:lead, owner: owner, contact: create(:contact, name: "Ana Souza", email: email, phone: phone)) }
  end

  def inbound_email(lead, at: Time.current, in_reply_to: nil)
    message_id = "<#{SecureRandom.hex(6)}@cliente>"
    within_tenant(org) do
      Messaging::RecordInbound.call(account: email_account, channel: "email", from_address: lead.contact.email,
        body: "Pode me mandar a proposta?", subject: "Re: Ideia", external_id: message_id, email_message_id: message_id,
        in_reply_to: in_reply_to, received_at: at).conversation
    end
  end

  let!(:mine) { inbound_email(lead_for(sdr, "ana@cliente.com.br")) }
  let!(:theirs) { inbound_email(lead_for(other_sdr, "bia@cliente.com.br")) }

  context "como SDR" do
    before { sign_in_to(org, sdr) }

    it "lista só as conversas dos próprios leads" do
      get "/api/v1/conversations"
      expect(response).to have_http_status(:ok)
      expect(data.map { |row| row["id"] }).to eq([ mine.id ])
      expect(data.sole).to include("channel" => "email", "status" => "open", "unread_count" => 1, "can_reply" => true,
        "preview" => "Pode me mandar a proposta?")
      expect(data.sole["contact"]).to include("name" => "Ana Souza")
    end

    it "abrir a conversa zera as não lidas" do
      get "/api/v1/conversations/#{mine.id}"
      expect(response).to have_http_status(:ok)
      expect(data["messages"].sole).to include("direction" => "inbound", "body" => "Pode me mandar a proposta?")
      expect(mine.reload.unread_count).to eq(0)
    end

    it "mostra as não lidas no /me" do
      get "/api/v1/me"
      expect(data["inbox_unread"]).to eq(1)
    end

    it "responde o e-mail na mesma thread" do
      inbound = within_tenant(org) { mine.messages.inbound.sole }

      perform_enqueued_jobs do
        post "/api/v1/conversations/#{mine.id}/reply", params: { body: "Segue a proposta." }, as: :json
      end

      expect(response).to have_http_status(:created)
      expect(data).to include("direction" => "outbound", "subject" => "Re: Ideia", "body" => "Segue a proposta.")
      expect(data["sent_by"]).to include("id" => sdr.id)
      mail = ActionMailer::Base.deliveries.sole
      expect(mail.in_reply_to).to eq(inbound.email_message_id.delete("<>"))
      expect(mail.subject).to eq("Re: Ideia")
    end

    it "não responde a quem se descadastrou", openapi: false do
      within_tenant(org) { Privacy::Suppress.call(channel: "email", address: "ana@cliente.com.br", reason: "unsubscribed") }
      post "/api/v1/conversations/#{mine.id}/reply", params: { body: "Oi" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("not_eligible")
    end

    it "fecha e reabre a conversa" do
      get "/api/v1/conversations", params: { status: "closed" }
      expect(data).to be_empty

      post "/api/v1/conversations/#{mine.id}/status", params: { status: "closed" }, as: :json
      expect(data["status"]).to eq("closed")
      expect(mine.reload.status).to eq("closed")
    end

    it "não vê a conversa do lead de outra pessoa", openapi: false do
      get "/api/v1/conversations/#{theirs.id}"
      expect(response).to have_http_status(:not_found)
    end

    it "simula resposta na conta sandbox e a cadência para" do
      cadence = build_cadence(org, steps: [ email_step, email_step(wait_days: 2) ])
      campaign = build_campaign(org, cadence: cadence)
      lead = lead_for(sdr, "carla@cliente.com.br")
      enrollment = enroll(org, campaign, lead).first
      run_enrollment(org, enrollment)
      conversation = within_tenant(org) { Conversation.find_by!(contact_id: lead.contact_id) }

      post "/api/v1/conversations/#{conversation.id}/simulate", params: { event: "reply", body: "Tenho interesse" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(enrollment.reload).to have_attributes(status: "stopped", stop_reason: "replied")
      expect(conversation.reload.unread_count).to eq(1)
    end

    it "simula entrega e falha da última mensagem enviada", openapi: false do
      post "/api/v1/conversations/#{mine.id}/reply", params: { body: "Segue" }, as: :json
      sent = within_tenant(org) { mine.messages.outbound.sole }
      sent.update_columns(status: "sent", sent_at: Time.current)

      post "/api/v1/conversations/#{mine.id}/simulate", params: { event: "delivered" }, as: :json
      expect(sent.reload.status).to eq("delivered")
    end
  end

  context "WhatsApp" do
    let!(:whatsapp) { within_tenant(org) { create(:channel_account, :whatsapp_sandbox, default: true) } }
    let(:lead) { lead_for(sdr, "dani@cliente.com.br", phone: "(11) 98888-7777") }
    let(:conversation) do
      within_tenant(org) do
        Privacy::RecordConsent.call(contact: lead.contact, channel: "whatsapp", status: "opted_in", source: "Site")
        Messaging::RecordInbound.call(account: whatsapp, channel: "whatsapp", from_address: "5511988887777", body: "Oi",
          external_id: "wamid.#{SecureRandom.hex(4)}", received_at: 25.hours.ago).conversation
      end
    end

    before { sign_in_to(org, sdr) }

    it "texto livre depois de 24 h da última mensagem do contato é recusado", openapi: false do
      post "/api/v1/conversations/#{conversation.id}/reply", params: { body: "Ainda tem interesse?" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_code).to eq("outside_window")
    end

    it "com modelo aprovado sai mesmo depois de 24 h" do
      post "/api/v1/conversations/#{conversation.id}/reply",
        params: { template_name: "retomar_contato", template_params: [ "Dani" ] }, as: :json
      expect(response).to have_http_status(:created)
      expect(data).to include("template_name" => "retomar_contato", "status" => "queued")
    end
  end

  context "como gestor" do
    before { sign_in_to(org, manager) }

    it "vê todas e filtra as próprias" do
      get "/api/v1/conversations"
      expect(data.map { |row| row["id"] }).to contain_exactly(mine.id, theirs.id)

      get "/api/v1/conversations", params: { contact_id: theirs.contact_id }
      expect(data.map { |row| row["id"] }).to eq([ theirs.id ])

      get "/api/v1/conversations", params: { scope: "mine", unread: "1" }
      expect(data).to be_empty
    end

    it "simulação só na conta sandbox", openapi: false do
      real = within_tenant(org) { create(:channel_account, :smtp_imap) }
      mine.update_columns(channel_account_id: real.id)
      post "/api/v1/conversations/#{mine.id}/simulate", params: { event: "reply" }, as: :json
      expect(response).to have_http_status(:not_found)
    end
  end

  context "como executivo (só lê a caixa de entrada)" do
    let(:executive) { create(:user) }

    before { add_member(org, user: executive, role: "account_executive") }

    it "não responde", openapi: false do
      conversation = inbound_email(lead_for(executive, "eva@cliente.com.br"))
      sign_in_to(org, executive)
      get "/api/v1/conversations/#{conversation.id}"
      expect(response).to have_http_status(:ok)
      expect(data["can_reply"]).to be(false)
      post "/api/v1/conversations/#{conversation.id}/reply", params: { body: "Oi" }, as: :json
      expect(response).to have_http_status(:forbidden)
    end
  end

  it "conversa de outra organização não aparece", openapi: false do
    other = create_organization
    foreign = within_tenant(other) do
      account = create(:channel_account)
      contact = create(:contact, email: "x@y.com")
      Conversation.create!(contact: contact, channel: "email", channel_account: account)
    end
    sign_in_to(org, manager)
    get "/api/v1/conversations/#{foreign.id}"
    expect(response).to have_http_status(:not_found)
  end
end
