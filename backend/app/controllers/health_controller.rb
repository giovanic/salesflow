class HealthController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  # Prontidão: banco e Redis respondendo. (/up, do Rails, só diz que o processo subiu.)
  def show
    checks = { database: check { ActiveRecord::Base.connection.select_value("SELECT 1") == 1 },
               redis: check { Sidekiq.redis { |conn| conn.call("PING") } == "PONG" } }
    healthy = checks.values.all?("ok")
    render json: { status: healthy ? "ok" : "degraded", checks: checks }, status: healthy ? :ok : :service_unavailable
  end

  # Números para o monitor externo, com `Authorization: Bearer METRICS_TOKEN`. Responde 503 quando há alerta, para um
  # monitor simples de disponibilidade já avisar. Sem token configurado, a rota não existe.
  def metrics
    token = ENV["METRICS_TOKEN"].presence
    return head :not_found unless token
    return head :unauthorized unless authenticate_with_http_token { |given, _| ActiveSupport::SecurityUtils.secure_compare(given, token) }

    snapshot = Monitoring::Snapshot.call
    render json: snapshot, status: snapshot[:alerts].empty? ? :ok : :service_unavailable
  end

  private

  def check
    yield ? "ok" : "fail"
  rescue StandardError
    "fail"
  end
end
