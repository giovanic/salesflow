module Cadences
  # Executa o próximo passo de uma inscrição (spec §6, Motor). Trava a inscrição e confere situação e horário,
  # então dois jobs para a mesma inscrição executam o passo uma vez (e o índice único de cadence_step_runs
  # garante o mesmo se algo escapar).
  #   - e-mail/WhatsApp só dentro da janela de envio; fora dela, `next_run_at` vai para a próxima abertura;
  #   - limite de mensagens do plano esgotado → espera um dia e tenta de novo;
  #   - não elegível ou sem conta → passo `skipped` com o motivo, e segue;
  #   - ligação/tarefa → tarefa para o dono do lead; o passo fica `waiting` até a tarefa ser concluída
  #     (ligação para telefone suprimido, sem telefone ou com opt-out → passo `skipped`, e segue).
  class RunEnrollment < ApplicationService
    MESSAGE_KINDS = %w[email whatsapp].freeze
    # Mensagens do mês esgotadas no plano: o passo espera e tenta de novo, até virar o mês ou o plano mudar.
    PLAN_LIMIT_WAIT = 1.day

    def initialize(enrollment:, now: Time.current)
      @enrollment = enrollment
      @now = now
    end

    def call
      transaction do
        @enrollment.lock!
        next unless due?
        next Interrupt.call(enrollment: @enrollment, reason: "lead_closed") unless lead.status == "open"
        next Interrupt.call(enrollment: @enrollment, reason: "contact_missing") if contact.nil?

        step = @enrollment.next_step
        next Schedule.complete!(@enrollment, at: @now) if step.nil?
        next @enrollment.update!(next_run_at: window.next_open_at(@now)) if message?(step) && !window.open?(@now)
        next @enrollment.update!(next_run_at: @now + PLAN_LIMIT_WAIT) if message?(step) && Plans::Limits.current.messages_exhausted?

        run = start_run(step)
        message?(step) ? send_message(step, run) : create_task(step, run)
      end
      @enrollment
    end

    private

    def due?
      @enrollment.active? && @enrollment.campaign.running? && @enrollment.next_run_at.present? &&
        @enrollment.next_run_at <= @now
    end

    def start_run(step)
      @enrollment.step_runs.create!(step: step, status: "done", ran_at: @now)
    end

    def send_message(step, run)
      subject, in_reply_to = subject_and_thread(step)
      account = ChannelAccount.sender_for(channel: step.kind, user: sender)
      message = Messaging::Enqueue.call(contact: contact, lead: lead, channel: step.kind, account: account,
        body: render(step.body), subject: subject, template: template(step), in_reply_to: in_reply_to,
        idempotency_key: "step_run:#{run.id}", step_run_id: run.id)
      run.update!(message_id: message.id)
      advance(step)
    rescue Messaging::NotEligible => e
      run.update!(status: "skipped", skip_reason: e.reason)
      advance(step)
    end

    def create_task(step, run)
      if step.kind == "call"
        verdict = Privacy::Eligibility.check(contact: contact, channel: "phone")
        unless verdict.ok
          run.update!(status: "skipped", skip_reason: verdict.reason)
          return advance(step)
        end
      end

      task = Activity.create!(kind: "task", lead: lead, user: lead.owner, subject: task_subject(step).truncate(160),
        body: task_body(step), due_at: window.next_open_at(@now), cadence_step_run_id: run.id)
      run.update!(status: "waiting", activity_id: task.id)
      @enrollment.update!(current_position: step.position, next_run_at: nil)
    end

    def advance(step)
      @enrollment.update!(current_position: step.position)
      Schedule.next!(@enrollment, from: @now)
    end

    def subject_and_thread(step)
      return [ render(step.subject), nil ] unless step.kind == "email" && step.reply_in_thread

      previous = Message.where(step_run_id: @enrollment.step_runs.select(:id), channel: "email").order(:created_at).last
      return [ Preview.reply_subject(previous.subject), previous.email_message_id ] if previous

      [ Preview.reply_subject(first_email_subject || @enrollment.campaign.name), nil ]
    end

    def first_email_subject
      step = @enrollment.cadence.steps.find { |candidate| candidate.kind == "email" && !candidate.reply_in_thread }
      step && render(step.subject)
    end

    def template(step)
      return if step.kind != "whatsapp"

      { name: step.template_name, language: step.template_language,
        params: Array(step.template_params).map { |param| render(param) } }
    end

    def task_subject(step)
      step.kind == "call" ? "Ligar para #{contact.name.presence || lead.display_name}" : render(step.subject)
    end

    def task_body(step)
      lines = []
      lines << "Telefone: #{contact.phone}" if step.kind == "call" && contact.phone.present?
      lines << render(step.body) if step.body.present?
      lines << "Campanha: #{@enrollment.campaign.name}"
      lines.join("\n\n")
    end

    def message?(step) = MESSAGE_KINDS.include?(step.kind)
    def render(text) = text && Template.render(text, contact: contact, sender: sender)
    def sender = lead.owner || @enrollment.campaign.owner
    def lead = @enrollment.lead
    def contact = @enrollment.contact
    def window = @enrollment.cadence.window(@enrollment.organization.timezone)
  end
end
