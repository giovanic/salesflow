# Prontidão: banco e Redis respondendo. (/up, do Rails, só diz que o processo subiu.)
class HealthController < ActionController::API
  def show
    checks = { database: check { ActiveRecord::Base.connection.select_value("SELECT 1") == 1 },
               redis: check { Sidekiq.redis { |conn| conn.call("PING") } == "PONG" } }
    healthy = checks.values.all?
    render json: { status: healthy ? "ok" : "degraded", checks: checks }, status: healthy ? :ok : :service_unavailable
  end

  private

  def check
    yield ? "ok" : "fail"
  rescue StandardError
    "fail"
  end
end
