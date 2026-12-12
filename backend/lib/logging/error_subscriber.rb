require "json"

module Logging
  # Todo erro de requisição ou de job vira uma linha `event: "error"` no log, com o que é preciso para achar a causa e
  # alertar no agregador. Sem dado pessoal: a mensagem de erro do banco traz valores da linha e fica de fora.
  class ErrorSubscriber
    APP_LINES = 5

    def report(error, handled:, severity:, context:, source: nil)
      Rails.logger.error({
        event: "error", error: error.class.name, message: message(error), handled: handled, severity: severity,
        source: source, job: context[:job]&.class&.name, request_id: Current.request_id,
        organization_id: ActsAsTenant.current_tenant&.id, user_id: Current.user&.id, backtrace: backtrace(error)
      }.compact.to_json)
    end

    private

    def message(error)
      return if error.is_a?(ActiveRecord::StatementInvalid) || error.is_a?(ActiveRecord::RecordInvalid)

      error.message.lines.first.to_s.strip.truncate(300)
    end

    def backtrace(error) = Rails.backtrace_cleaner.clean(error.backtrace || []).first(APP_LINES)
  end
end
