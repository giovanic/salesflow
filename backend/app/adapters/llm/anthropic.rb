module Llm
  # Claude pela gem oficial `anthropic`: uma chamada por pedido, sem ferramentas, com saída estruturada
  # (JSON Schema do recurso) e fallback do provedor quando o modelo recusa.
  class Anthropic
    FALLBACK_BETA = "server-side-fallback-2026-07-01".freeze
    UNAVAILABLE = [
      ::Anthropic::Errors::APIConnectionError, ::Anthropic::Errors::RateLimitError,
      ::Anthropic::Errors::InternalServerError, ::Anthropic::Errors::RequestTimeoutError
    ].freeze
    MISCONFIGURED = [
      ::Anthropic::Errors::AuthenticationError, ::Anthropic::Errors::PermissionDeniedError,
      ::Anthropic::Errors::NotFoundError, ::Anthropic::Errors::BadRequestError
    ].freeze

    def initialize(api_key: ENV.fetch("ANTHROPIC_API_KEY", nil), base_url: ENV["ANTHROPIC_BASE_URL"].presence,
                   model: Ai::Config.anthropic_model, max_retries: 2, timeout: 60)
      raise Errors::Misconfigured, "ANTHROPIC_API_KEY não configurada" if api_key.blank?

      @model = model

      @client = ::Anthropic::Client.new(api_key: api_key, base_url: base_url, max_retries: max_retries, timeout: timeout)
    end

    def generate(feature:, system:, input:, schema:, max_tokens:, effort:) # rubocop:disable Lint/UnusedMethodArgument
      response = @client.beta.messages.create(
        model: @model, max_tokens: max_tokens, system_: system,
        messages: [ { role: "user", content: input } ],
        output_config: { effort: effort.to_sym, format_: { type: :json_schema, schema: Ai::SchemaValidator.provider_schema(schema) } },
        betas: [ FALLBACK_BETA ], fallbacks: :default
      )
      build_result(response)
    rescue *UNAVAILABLE => error
      raise Errors::Unavailable, error.message
    rescue *MISCONFIGURED => error
      raise Errors::Misconfigured, error.message
    end

    private

    def build_result(response)
      stop_reason = response.stop_reason.to_s
      raise Errors::Refused, "o modelo recusou o pedido" if stop_reason == "refusal"
      raise Errors::InvalidOutput, "saída cortada (max_tokens)" if stop_reason == "max_tokens"

      text = response.content.select { |block| block.type == :text }.map(&:text).join
      output = JSON.parse(text)
      raise Errors::InvalidOutput, "a saída não é um objeto JSON" unless output.is_a?(Hash)

      usage = response.usage
      Result.new(output: output, model: response.model.to_s, input_tokens: usage.input_tokens.to_i,
        output_tokens: usage.output_tokens.to_i, cache_read_tokens: usage.cache_read_input_tokens.to_i,
        stop_reason: stop_reason)
    rescue JSON::ParserError
      raise Errors::InvalidOutput, "a saída não é JSON"
    end
  end
end
