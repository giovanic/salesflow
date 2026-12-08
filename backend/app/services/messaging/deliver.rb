module Messaging
  # Entrega uma mensagem do outbox (spec §3):
  # 1. reivindica (UPDATE condicional queued → sending): só uma execução segue;
  # 2. revalida conta, elegibilidade e (cadência) se a inscrição continua ativa;
  # 3. respeita o limite diário da caixa;
  # 4. chama o provedor e classifica a falha (temporária, permanente, credencial).
  class Deliver < ApplicationService
    RETRY_DELAYS = [ 1, 5, 15, 60, 180 ].map(&:minutes).freeze
    MAX_ATTEMPTS = RETRY_DELAYS.size + 1
    OUTSIDE_WINDOW = "Mais de 24 h desde a última mensagem do contato: use um modelo aprovado".freeze

    def initialize(message:)
      @message = message
    end

    def call
      return @message unless claim!

      account = @message.channel_account
      return finish(status: "failed", error_code: "no_channel_account", error_message: "Conta excluída") if account.nil?
      return release if !account.active?

      unless @message.compliance_notice
        verdict = Privacy::Eligibility.check(contact: @message.contact, channel: @message.channel)
        return finish(status: "canceled", error_code: verdict.reason, error_message: NotEligible::REASONS[verdict.reason]) unless verdict.ok
      end
      return finish(status: "failed", error_code: "outside_window", error_message: OUTSIDE_WINDOW) if outside_window?
      return release(next_attempt_at: next_day_start) if daily_limit_reached?(account)

      with_enrollment_lock do |stopped_reason|
        next finish(status: "canceled", error_code: "enrollment_stopped", error_message: stopped_reason) if stopped_reason

        send_through(account)
      end
      @message
    end

    private

    def claim!
      now = Time.current
      claimed = Message.where(id: @message.id, status: "queued")
        .where("next_attempt_at IS NULL OR next_attempt_at <= ?", now)
        .update_all(status: "sending", updated_at: now)
      @message.reload
      claimed == 1
    end

    def send_through(account)
      result = account.adapter.deliver(@message)
      @message.update!(status: "sent", sent_at: Time.current, attempts: @message.attempts + 1, next_attempt_at: nil,
        provider_message_id: result.provider_message_id, error_code: nil, error_message: nil)
    rescue Channels::Errors::AuthFailed => e
      account.update!(status: "error", status_message: e.message.to_s.truncate(500), last_checked_at: Time.current)
      release(error_message: e.message)
    rescue Channels::Errors::Permanent => e
      finish(status: "failed", error_code: e.code&.to_s, error_message: e.message, attempted: true)
    rescue Channels::Errors::Transient, StandardError => e
      Rails.error.report(e, handled: true, context: { message_id: @message.id }) unless e.is_a?(Channels::Errors::Base)
      retry_later(e)
    end

    def retry_later(error)
      attempts = @message.attempts + 1
      if attempts >= MAX_ATTEMPTS
        return finish(status: "failed", error_code: "max_attempts", error_message: error.message, attempted: true)
      end

      @message.update!(status: "queued", attempts: attempts, next_attempt_at: RETRY_DELAYS[attempts - 1].from_now,
        error_message: error.message.to_s.truncate(500))
    end

    # Volta para a fila sem contar tentativa (conta em erro ou limite diário).
    def release(next_attempt_at: nil, error_message: nil)
      attributes = { status: "queued", next_attempt_at: next_attempt_at }
      attributes[:error_message] = error_message.to_s.truncate(500) if error_message
      @message.update!(attributes)
      @message
    end

    def finish(status:, error_code: nil, error_message: nil, attempted: false)
      @message.update!(status: status, error_code: error_code, error_message: error_message.to_s.truncate(500).presence,
        next_attempt_at: nil, attempts: @message.attempts + (attempted ? 1 : 0))
      after_final_failure if status.in?(%w[failed canceled])
      @message
    end

    # Mensagem de passo de cadência: trava a inscrição durante o envio (Cadences::Interrupt trava a mesma linha).
    # Se ela parou (resposta, reunião, descadastro…) depois de a mensagem entrar na fila, o envio é cancelado.
    def with_enrollment_lock
      run = step_run
      return yield(nil) if run.nil?

      Message.transaction do
        enrollment = run.enrollment.lock!
        yield(enrollment.stopped? ? "Cadência interrompida (#{enrollment.stop_reason})" : nil)
      end
    end

    # Falha definitiva marca o passo (`failed` com o código do provedor; cancelada, `skipped`); a cadência segue.
    def after_final_failure
      run = step_run
      return if run.nil? || run.status != "done"

      run.update!(status: @message.canceled? ? "skipped" : "failed", skip_reason: @message.error_code)
    end

    def step_run = @message.step_run_id && CadenceStepRun.find_by(id: @message.step_run_id)

    # Texto livre no WhatsApp só até 24 h depois da última mensagem do contato (regra da Meta).
    def outside_window?
      @message.channel == "whatsapp" && @message.template_name.blank? && !@message.conversation.whatsapp_window_open?
    end

    def daily_limit_reached?(account)
      return false unless @message.channel == "email"

      sent_today = Message.outbound.where(channel_account_id: account.id)
        .where(sent_at: day_start..).count
      sent_today >= account.daily_limit
    end

    def zone = ActiveSupport::TimeZone[@message.organization.timezone] || Time.zone
    def day_start = zone.now.beginning_of_day
    def next_day_start = day_start + 1.day
  end
end
