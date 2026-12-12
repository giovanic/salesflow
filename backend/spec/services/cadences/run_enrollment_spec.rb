require "rails_helper"

RSpec.describe Cadences::RunEnrollment do
  let!(:org) { create_organization }
  let(:sdr) { create(:user, name: "Sofia SDR") }
  let!(:account) { within_tenant(org) { create(:channel_account, default: true) } }
  let(:company) { within_tenant(org) { create(:company, name: "Acme") } }
  let(:contact) do
    within_tenant(org) { create(:contact, name: "Ana Souza", email: "ana@cliente.com.br", phone: "(11) 98888-7777", company: company) }
  end
  let(:lead) { within_tenant(org) { create(:lead, contact: contact, owner: sdr) } }

  before { add_member(org, user: sdr) }

  def setup(steps, **attributes)
    cadence = build_cadence(org, steps: steps, **attributes)
    campaign = build_campaign(org, cadence: cadence)
    [ campaign, enroll(org, campaign, lead).first ]
  end

  it "executa o primeiro e-mail, grava o passo e agenda o próximo pela espera" do
    freeze_time do
      _, enrollment = setup([ email_step, email_step(wait_days: 2, subject: "Retomando") ])
      run_enrollment(org, enrollment)
      enrollment.reload
      run = within_tenant(org) { enrollment.step_runs.sole }
      expect(run).to have_attributes(status: "done", ran_at: Time.current)
      message = within_tenant(org) { Message.find(run.message_id) }
      expect(message).to have_attributes(status: "queued", subject: "Ideia para Acme", body: "Oi Ana",
        idempotency_key: "step_run:#{run.id}", lead_id: lead.id)
      expect(enrollment).to have_attributes(current_position: 1, next_run_at: 2.days.from_now, status: "active")
    end
  end

  it "executa o passo uma vez mesmo com dois jobs (teste crítico 5)" do
    _, enrollment = setup([ email_step, email_step(wait_days: 2) ])
    2.times { run_enrollment(org, enrollment) }
    within_tenant(org) do
      expect(CadenceStepRun.count).to eq(1)
      expect(Message.count).to eq(1)
    end
  end

  it "passo vencido fora da janela vai para a próxima abertura no fuso da organização" do
    friday_night = Time.find_zone("America/Sao_Paulo").parse("2026-12-11 20:00")
    travel_to friday_night
    _, enrollment = setup([ email_step ], send_days: [ 1, 2, 3, 4, 5 ], send_start_minute: 540, send_end_minute: 1080)

    run_enrollment(org, enrollment, now: friday_night)

    expect(within_tenant(org) { CadenceStepRun.count }).to eq(0)
    expect(enrollment.reload.next_run_at).to eq(Time.find_zone("America/Sao_Paulo").parse("2026-12-14 09:00"))
  end

  it "pula o passo para quem não pode receber e segue" do
    _, enrollment = setup([ email_step, email_step(wait_days: 1) ])
    within_tenant(org) { contact.update!(email: nil) }

    run_enrollment(org, enrollment)

    run = within_tenant(org) { CadenceStepRun.sole }
    expect(run).to have_attributes(status: "skipped", skip_reason: "no_address")
    expect(enrollment.reload.current_position).to eq(1)
  end

  it "pula o passo sem conta para enviar" do
    within_tenant(org) { account.update!(status: "disabled") }
    _, enrollment = setup([ email_step ])
    run_enrollment(org, enrollment)
    expect(within_tenant(org) { CadenceStepRun.sole.skip_reason }).to eq("no_channel_account")
  end

  it "ligação para telefone suprimido (pediu para não ligar) é pulada, sem tarefa" do
    campaign = build_campaign(org, cadence: build_cadence(org, steps: [ { kind: "call", wait_minutes: 0 }, email_step(wait_days: 1) ]),
      status: "draft")
    enrollment = enroll(org, campaign, lead).first
    within_tenant(org) do
      Privacy::Suppress.call(channel: "phone", address: "(11) 95555-4444", reason: "unsubscribed")
      contact.update!(phone: "11 95555-4444")
      Campaigns::ChangeStatus.call(campaign: campaign, status: "running")
    end
    run_enrollment(org, enrollment)

    run = within_tenant(org) { CadenceStepRun.sole }
    expect(run).to have_attributes(status: "skipped", skip_reason: "suppressed", activity_id: nil)
    expect(within_tenant(org) { Activity.where(kind: "task").count }).to eq(0)
    expect(enrollment.reload).to have_attributes(status: "active", current_position: 1)
  end

  it "ligação vira tarefa do dono com o número e espera a conclusão" do
    _, enrollment = setup([ { kind: "call", wait_minutes: 0, body: "Confirmar interesse" }, email_step(wait_days: 1) ])

    run_enrollment(org, enrollment)

    task = within_tenant(org) { Activity.sole }
    expect(task).to have_attributes(kind: "task", user_id: sdr.id, lead_id: lead.id, subject: "Ligar para Ana Souza")
    expect(task.body).to include("(11) 98888-7777", "Confirmar interesse")
    expect(within_tenant(org) { CadenceStepRun.sole.status }).to eq("waiting")
    expect(enrollment.reload.next_run_at).to be_nil

    run_enrollment(org, enrollment)
    expect(within_tenant(org) { CadenceStepRun.count }).to eq(1)

    travel 3.hours do
      within_tenant(org) { Crm::SaveActivity.call(activity: task.reload, attributes: { completed: true }) }
      expect(within_tenant(org) { CadenceStepRun.sole.status }).to eq("done")
      expect(enrollment.reload.next_run_at).to be_within(1.second).of(1.day.from_now)
    end
  end

  it "conclui depois do último passo" do
    _, enrollment = setup([ email_step ])
    run_enrollment(org, enrollment)
    expect(enrollment.reload).to have_attributes(status: "completed", next_run_at: nil)
    expect(within_tenant(org) { lead.history_events.where(action: "cadence_completed").count }).to eq(1)
  end

  it "campanha pausada dias e retomada executa um passo só e agenda o seguinte a partir de agora" do
    steps = [ email_step, email_step(wait_days: 1), email_step(wait_days: 1), email_step(wait_days: 1) ]
    campaign, enrollment = setup(steps)
    run_enrollment(org, enrollment)
    within_tenant(org) { Campaigns::ChangeStatus.call(campaign: campaign, status: "paused") }

    travel 4.days do
      within_tenant(org) { Campaigns::ChangeStatus.call(campaign: campaign, status: "running") }
      3.times do
        within_tenant(org) { Cadences::Tick.call }
        perform_enqueued_jobs(only: RunEnrollmentJob)
      end
      expect(within_tenant(org) { CadenceStepRun.count }).to eq(2)
      expect(enrollment.reload.next_run_at).to be_within(1.second).of(1.day.from_now)
    end
  end

  it "não executa com a campanha pausada" do
    campaign, enrollment = setup([ email_step ])
    within_tenant(org) { Campaigns::ChangeStatus.call(campaign: campaign, status: "paused") }
    run_enrollment(org, enrollment)
    expect(within_tenant(org) { CadenceStepRun.count }).to eq(0)
  end

  it "responde na mesma thread do e-mail anterior" do
    _, enrollment = setup([ email_step(subject: "Proposta"), email_step(wait_days: 1, reply_in_thread: true, subject: nil) ])
    run_enrollment(org, enrollment)
    first = within_tenant(org) { Message.sole }

    travel 1.day + 1.minute do
      run_enrollment(org, enrollment)
    end

    second = within_tenant(org) { Message.where.not(id: first.id).sole }
    expect(second).to have_attributes(subject: "Re: Proposta", in_reply_to: first.email_message_id)
  end

  it "WhatsApp usa o modelo com os parâmetros preenchidos" do
    whatsapp = within_tenant(org) { create(:channel_account, :whatsapp_sandbox, default: true) }
    within_tenant(org) { Privacy::RecordConsent.call(contact: contact, channel: "whatsapp", status: "opted_in", source: "Site") }
    _, enrollment = setup([ { kind: "whatsapp", wait_minutes: 0, template_name: "primeiro_contato", template_language: "pt_BR",
                              template_params: [ "{{contato.primeiro_nome}}", "{{remetente.nome}}" ] } ])

    run_enrollment(org, enrollment)

    message = within_tenant(org) { Message.sole }
    expect(message).to have_attributes(channel: "whatsapp", channel_account_id: whatsapp.id, template_name: "primeiro_contato",
      template_params: [ "Ana", "Sofia SDR" ])
  end
end
