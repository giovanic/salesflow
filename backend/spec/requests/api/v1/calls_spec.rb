require "rails_helper"

RSpec.describe "Registro de ligação", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:sdr) { create(:user, name: "Sofia SDR") }
  let(:other_sdr) { create(:user) }
  let(:contact) { within_tenant(org) { create(:contact, name: "Ana Souza", email: "ana@cliente.com.br", phone: "(11) 98888-7777") } }
  let(:lead) { within_tenant(org) { create(:lead, contact: contact, owner: sdr) } }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
    lead
    sign_in_to(org, sdr)
  end

  it "registra a ligação como atividade" do
    post "/api/v1/leads/#{lead.id}/calls", params: { outcome: "answered", notes: "Pediu proposta até sexta" }, as: :json

    expect(response).to have_http_status(:created)
    expect(data).to include("kind" => "call", "outcome" => "Atendeu", "body" => "Pediu proposta até sexta",
      "subject" => "Ligação para Ana Souza")
    expect(within_tenant(org) { lead.activities.where(kind: "call").count }).to eq(1)
  end

  it "conclui a tarefa da cadência e a cadência segue" do
    within_tenant(org) { create(:channel_account, default: true) }
    cadence = build_cadence(org, steps: [ { kind: "call", wait_minutes: 0, body: "Roteiro" }, email_step(wait_days: 1) ])
    enrollment = enroll(org, build_campaign(org, cadence: cadence), lead).first
    run_enrollment(org, enrollment)
    task = within_tenant(org) { Activity.find_by!(kind: "task") }

    post "/api/v1/leads/#{lead.id}/calls", params: { outcome: "no_answer", task_id: task.id }, as: :json

    expect(response).to have_http_status(:created)
    expect(task.reload.completed_at).to be_present
    expect(within_tenant(org) { CadenceStepRun.sole.status }).to eq("done")
    expect(enrollment.reload.next_run_at).to be_within(1.minute).of(1.day.from_now)
  end

  it "a tarefa do passo de ligação traz o telefone do contato" do
    within_tenant(org) { create(:channel_account, default: true) }
    cadence = build_cadence(org, steps: [ { kind: "call", wait_minutes: 0, body: "Roteiro" } ])
    run_enrollment(org, enroll(org, build_campaign(org, cadence: cadence), lead).first)

    get "/api/v1/activities", params: { mine: "true" }

    expect(data.sole).to include("kind" => "task", "subject" => "Ligar para Ana Souza", "call_phone" => "(11) 98888-7777")
  end

  it "pediu para não ligar: suprime o telefone e para a cadência" do
    within_tenant(org) { create(:channel_account, default: true) }
    enrollment = enroll(org, build_campaign(org, cadence: build_cadence(org, steps: [ email_step ])), lead).first

    post "/api/v1/leads/#{lead.id}/calls", params: { outcome: "do_not_call" }, as: :json

    expect(response).to have_http_status(:created)
    within_tenant(org) do
      expect(Suppression.find_by!(channel: "phone")).to have_attributes(address: "+5511988887777", reason: "unsubscribed")
      expect(contact.consent_for("phone")&.status).to eq("opted_out")
    end
    expect(enrollment.reload).to have_attributes(status: "stopped", stop_reason: "opted_out")
  end

  it "resultado desconhecido é recusado", openapi: false do
    post "/api/v1/leads/#{lead.id}/calls", params: { outcome: "talvez" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "não registra no lead de outra pessoa", openapi: false do
    theirs = within_tenant(org) { create(:lead, contact: create(:contact, email: "b@x.com"), owner: other_sdr) }
    post "/api/v1/leads/#{theirs.id}/calls", params: { outcome: "answered" }, as: :json
    expect(response).to have_http_status(:not_found)
  end
end
