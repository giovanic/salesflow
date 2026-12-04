require "json"
require "logger"

# Formata cada linha de log como um objeto JSON (timestamp, nível, tags e mensagem),
# pronto para agregadores (Loki, Datadog, CloudWatch).
class JsonLogFormatter < ::Logger::Formatter
  def call(severity, time, progname, msg)
    payload = {
      ts: time.utc.iso8601(3),
      level: severity,
      progname: progname,
      tags: (current_tags if respond_to?(:current_tags)).presence,
      message: msg.is_a?(String) ? msg.strip : msg.inspect
    }.compact
    "#{payload.to_json}\n"
  end
end
