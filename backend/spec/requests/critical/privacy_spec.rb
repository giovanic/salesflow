require "rails_helper"

# Teste crítico 9 de ponta a ponta: o titular anonimizado não volta a receber nada, nem se for importado de novo, e os
# números da operação não mudam.
RSpec.describe "Teste crítico de privacidade", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:email) { "ana@cliente.com.br" }
  let(:phone) { "(11) 98888-7777" }
  let(:contact) { within_tenant(org) { create(:contact, name: "Ana Titular", email: email, phone: phone) } }
  let!(:lead) { within_tenant(org) { create(:lead, contact: contact, owner: owner) } }
  let(:cadence) { build_cadence(org, steps: [ email_step, email_step(wait_days: 2) ]) }

  before do
    within_tenant(org) { create(:channel_account, default: true) }
    sign_in_to(org, owner)
    perform_enqueued_jobs { enroll(org, build_campaign(org, cadence: cadence), lead) }
  end

  def deliveries = ActionMailer::Base.deliveries.count { |mail| mail.to == [ email ] }

  def anonymize
    post "/api/v1/privacy_requests", params: { kind: "deletion", subject_name: "Ana Titular", subject_email: email }, as: :json
    url = "/api/v1/privacy_requests/#{data['id']}"
    post "#{url}/verify_identity"
    get "#{url}/matches"
    put "#{url}/contacts", params: { contact_ids: data["contacts"].pluck("id") }, as: :json
    post "#{url}/anonymize", params: { confirmation: "Ana Titular" }, as: :json
    expect(response).to have_http_status(:ok)
  end

  def analytics
    get "/api/v1/analytics/summary"
    summary = data
    get "/api/v1/analytics/productivity"
    [ summary, data ]
  end

  it "9: titular anonimizado não recebe mais nada e os números ficam iguais" do
    expect(deliveries).to eq(1)
    within_tenant(org) do
      create(:activity, lead: lead, user: owner, kind: "call", subject: "Ligação")
      create(:meeting, lead: lead, assigned_to: owner, booked_by: owner, scheduled_at: 1.hour.from_now)
    end
    before = analytics

    anonymize

    expect(analytics).to eq(before)

    # A cadência não segue.
    travel(3.days) { perform_enqueued_jobs { Cadences::TickJob.perform_now } }
    expect(deliveries).to eq(1)

    # Nem a resposta manual na conversa antiga.
    conversation = within_tenant(org) { Conversation.sole }
    post "/api/v1/conversations/#{conversation.id}/reply", params: { body: "Oi, Ana" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(error_code).to eq("not_eligible")
  end

  it "9: reimportado com os mesmos dados, o contato é criado mas nenhum canal envia" do
    anonymize
    file = csv_upload([ %w[Nome E-mail Telefone], [ "Ana Titular", email, "11988887777" ] ])
    post "/api/v1/data_imports", params: { kind: "leads", file: file }
    id = data["id"]
    patch "/api/v1/data_imports/#{id}", params: { mapping: %w[contact_name contact_email contact_phone],
      options: { legal_basis: "legitimate_interest" } }, as: :json
    expect(response).to have_http_status(:ok)
    perform_enqueued_jobs(only: DataImportJob) { post "/api/v1/data_imports/#{id}/start" }

    imported = within_tenant(org) { Contact.identified.find_by!(email: email) }
    expect(imported.id).not_to eq(contact.id)
    within_tenant(org) do
      verdicts = ContactConsent::CHANNELS.index_with { |channel| Privacy::Eligibility.check(contact: imported, channel: channel) }
      expect(verdicts.values.map(&:ok)).to all(be(false))
      expect(verdicts.values.map(&:reason)).to all(eq("suppressed"))
      expect(Suppression.pluck(:address).compact).to be_empty
    end

    campaign = build_campaign(org, cadence: cadence)
    new_lead = within_tenant(org) { imported.leads.sole }
    post "/api/v1/campaigns/#{campaign.id}/add_leads", params: { lead_ids: [ new_lead.id ] }, as: :json
    expect(data).to include("added" => 0, "skipped" => { "not_eligible" => [ new_lead.id ] })
    expect(deliveries).to eq(1)
  end
end
