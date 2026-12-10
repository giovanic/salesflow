module Ai
  # Configuração do AI Copilot: provedor, modelo, preços e parâmetros por recurso (`config/ai.yml` + variáveis de ambiente).
  module Config
    module_function

    def provider
      return "sandbox" if Rails.env.test? || ENV["ANTHROPIC_API_KEY"].blank?

      ENV.fetch("AI_PROVIDER", "anthropic").presence_in(%w[anthropic sandbox]) || "anthropic"
    end

    def model = provider == "sandbox" ? "sandbox" : anthropic_model
    def anthropic_model = ENV.fetch("AI_MODEL", "claude-opus-5-5")
    def feature(key) = settings.dig(:features, key.to_sym) || raise(ArgumentError, "recurso de IA desconhecido: #{key}")
    def monthly_credits_default = Integer(ENV.fetch("AI_MONTHLY_CREDITS", 3000))
    def monthly_credits_max = Integer(ENV.fetch("AI_MONTHLY_CREDITS_MAX", 10_000))
    def user_daily_limit_default = 100

    # Custo em micro-dólares (US$ × 10⁶). Modelo sem preço conhecido custa como o Opus, para não subestimar o limite.
    def micros(model:, input_tokens:, output_tokens:, cache_read_tokens: 0)
      price = settings.dig(:prices, model.to_sym) || settings.dig(:prices, :"claude-opus-5-5")
      ((input_tokens * price[:input]) + (output_tokens * price[:output]) + (cache_read_tokens * price[:cache_read])).ceil
    end

    def settings = Rails.application.config_for(:ai)
  end
end
