# Nunca inclui credenciais: só `has_credentials`.
class ChannelAccountSerializer < ApplicationSerializer
  def as_json
    {
      id: record.id, channel: record.channel, provider: record.provider, name: record.name,
      user: record.user && { id: record.user.id, name: record.user.name },
      default: record.default, status: record.status, status_message: record.status_message,
      daily_limit: record.daily_limit, settings: public_settings, has_credentials: record.credentials.any?,
      webhook_url: record.webhook_url, verify_token: (record.verify_token if record.provider == "whatsapp_cloud"),
      last_checked_at: time(record.last_checked_at), created_at: time(record.created_at),
      updated_at: time(record.updated_at)
    }
  end

  private

  def public_settings = record.settings.to_h.except("templates").merge("templates_count" => templates_count)
  def templates_count = Array(record.settings.to_h["templates"]).size
end
