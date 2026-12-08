module Ai
  # Cria um pedido de IA (spec §2, passos 1 a 3): valida permissão, visibilidade e parâmetros, monta o contexto,
  # reaproveita um resultado igual das últimas 24 h ou reserva o consumo e enfileira o job.
  # Devolve [AiRequest, reaproveitado?].
  class CreateRequest < ApplicationService
    REUSE_WINDOW = 24.hours
    CHARS_PER_TOKEN = 3

    def initialize(context:, feature:, record_id: nil, params: {}, force: false)
      @context = context
      @feature_key = feature
      @record_id = record_id
      @params = params
      @force = ActiveModel::Type::Boolean.new.cast(force)
    end

    def call
      feature = Features.fetch(@feature_key)
      organization = @context.organization
      raise Pundit::NotAuthorizedError unless @context.can?("ai.use")
      unless Settings.new(organization).enabled?
        raise ApplicationError::BusinessRule.new("A IA está desativada nesta organização", code: "ai_disabled")
      end

      params = feature.validate_params!(@params)
      record = feature.find_record(@context, @record_id)
      feature.authorize!(@context, record)
      system, input = Prompt.build(feature, feature.build_context(@context, record, params), params)
      attributes = {
        user_id: @context.user.id, feature: feature.key, params: params, provider: Config.provider, model: Config.model,
        input_digest: Digest::SHA256.hexdigest([ Config.model, system, input ].join("\u0000"))
      }
      attributes[feature.subject_column] = record.id if record

      reusable = !@force && reusable_for(attributes)
      return [ reuse(reusable, attributes), true ] if reusable

      [ enqueue(organization, feature, attributes, system, input), false ]
    end

    private

    def reusable_for(attributes)
      AiRequest.where(attributes.slice(:user_id, :feature, :input_digest, :lead_id, :conversation_id, :meeting_id, :cadence_id))
        .where(status: "succeeded", created_at: REUSE_WINDOW.ago..).order(created_at: :desc).first
    end

    def reuse(original, attributes)
      AiRequest.create!(attributes.merge(status: "succeeded", result: original.result,
        reused_from_id: original.reused_from_id || original.id, started_at: Time.current, finished_at: Time.current))
    end

    def enqueue(organization, feature, attributes, system, input)
      reserve = Config.micros(model: attributes[:model], input_tokens: (system.length + input.length) / CHARS_PER_TOKEN,
        output_tokens: Config.feature(feature.key)[:max_tokens])
      request = transaction do
        Limits.reserve!(organization: organization, user: @context.user, micros: reserve)
        AiRequest.create!(attributes.merge(status: "pending", reserved_micros: reserve))
      end
      RunRequestJob.perform_later(organization.id, request.id)
      request
    end
  end
end
