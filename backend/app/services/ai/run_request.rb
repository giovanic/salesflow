module Ai
  # Executa um pedido (spec §2, passos 4 e 5): reivindica, remonta o contexto com o acesso atual da pessoa,
  # chama o provedor, valida a saída e grava resultado e consumo. Nunca muda nada além do próprio pedido.
  class RunRequest < ApplicationService
    ERRORS = {
      Llm::Errors::Unavailable => [ "failed", "provider_unavailable" ],
      Llm::Errors::Refused => [ "refused", "refused" ],
      Llm::Errors::InvalidOutput => [ "failed", "invalid_output" ],
      Llm::Errors::Misconfigured => [ "failed", "provider_misconfigured" ]
    }.freeze

    def initialize(request)
      @request = request
    end

    def call
      now = Time.current
      claimed = AiRequest.where(id: @request.id, status: "pending").update_all(status: "running", started_at: now, updated_at: now)
      return @request.reload if claimed.zero?

      @request.reload
      @started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      run
    rescue ActiveRecord::RecordNotFound, Pundit::NotAuthorizedError
      finish("failed", error_code: "forbidden")
    rescue ApplicationError::BusinessRule => error
      finish("failed", error_code: error.code)
    rescue *ERRORS.keys => error
      Rails.logger.error("[ai] #{@request.feature} #{@request.id}: #{error.class}: #{error.message}") if error.is_a?(Llm::Errors::Misconfigured)
      status, code = ERRORS.fetch(error.class)
      finish(status, error_code: code)
    end

    private

    def run
      feature = Features.fetch(@request.feature)
      context = authorization_context
      record = feature.find_record(context, @request[feature.subject_column]) if feature.subject
      feature.authorize!(context, record)
      system, input = Prompt.build(feature, feature.build_context(context, record, @request.params), @request.params)
      settings = Config.feature(feature.key)

      result = Llm::Registry.for(@request.provider).generate(feature: feature.key, system: system, input: input,
        schema: feature.schema, max_tokens: settings[:max_tokens], effort: settings[:effort])
      errors = SchemaValidator.errors(feature.schema, result.output)
      errors += feature.output_errors(result.output, record) if errors.empty?
      if errors.any?
        Rails.logger.warn("[ai] #{feature.key} #{@request.id}: saída fora do esquema (#{errors.first(5).join('; ')})")
        return finish("failed", error_code: "invalid_output", usage: result)
      end

      finish("succeeded", result: result.output, usage: result)
    end

    def authorization_context
      membership = @request.user&.membership_in(@request.organization_id)
      raise Pundit::NotAuthorizedError unless membership

      AuthorizationContext.new(user: @request.user, membership: membership)
    end

    def finish(status, error_code: nil, result: nil, usage: nil)
      attributes = { status: status, error_code: error_code, result: result, reserved_micros: 0, finished_at: Time.current }
      attributes[:latency_ms] = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - @started) * 1000).round if @started
      if usage
        attributes.merge!(model: usage.model, input_tokens: usage.input_tokens, output_tokens: usage.output_tokens,
          cache_read_tokens: usage.cache_read_tokens,
          cost_micros: Config.micros(model: usage.model, input_tokens: usage.input_tokens,
            output_tokens: usage.output_tokens, cache_read_tokens: usage.cache_read_tokens))
      end
      @request.update!(attributes)
      @request
    end
  end
end
