# `record` é um Ai::Settings.
class AiSettingsSerializer < ApplicationSerializer
  def as_json
    data = record.to_h
    enabled_by = data[:enabled_by_id] && User.find_by(id: data[:enabled_by_id])
    {
      enabled: data[:enabled], enabled_at: data[:enabled_at],
      enabled_by: enabled_by && { id: enabled_by.id, name: enabled_by.name },
      monthly_credit_limit: data[:monthly_credit_limit], monthly_credit_max: Ai::Config.monthly_credits_max,
      user_daily_limit: data[:user_daily_limit], provider: Ai::Config.provider, model: Ai::Config.model
    }
  end
end
