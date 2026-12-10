module Ai
  module Features
    # Contrato de um recurso de IA (métodos de classe):
    #   key, subject (:lead, :conversation, :meeting, :cadence ou nil), permitted_params, validate_params!(params),
    #   find_record(context, id), authorize!(context, record), build_context(context, record, params),
    #   schema, instructions, output_errors(output, record) (checagens além do esquema).
    # A IA não tem ferramentas: o recurso só monta o contexto e diz o formato da resposta.
    class Base
      SUBJECT_MODELS = { lead: "Lead", conversation: "Conversation", meeting: "Meeting", cadence: "Cadence" }.freeze
      INSTRUCTION_MAX = 300

      class << self
        def key = name.demodulize.underscore
        def subject = :lead
        def subject_column = subject && :"#{subject}_id"
        def permitted_params = %w[instrucao]

        def validate_params!(params)
          params = params.to_h.stringify_keys.slice(*permitted_params)
          if params["instrucao"].present? && params["instrucao"].to_s.length > INSTRUCTION_MAX
            invalid!("A instrução pode ter até #{INSTRUCTION_MAX} caracteres")
          end
          params.compact_blank
        end

        # Registro que a pessoa vê; fora do escopo dela é 404, como nas demais rotas.
        def find_record(context, id)
          return nil unless subject

          scope_for(context).find(id)
        end

        def authorize!(context, _record)
          raise Pundit::NotAuthorizedError unless context.can?("ai.use")
        end

        def output_errors(_output, _record) = []

        private

        def scope_for(context)
          model = SUBJECT_MODELS.fetch(subject).constantize
          Pundit::PolicyFinder.new(model).scope!.new(context, model.all).resolve
        end

        def invalid!(message) = raise(ApplicationError::BusinessRule.new(message, code: "validation_failed"))

        # Atalhos para os esquemas (todo objeto fecha propriedades extras e exige todos os campos).
        def object(properties)
          { "type" => "object", "additionalProperties" => false, "required" => properties.keys, "properties" => properties }
        end

        def text(max, null: false) = { "type" => null ? %w[string null] : "string", "maxLength" => max }
        def texts(max_items, max) = { "type" => "array", "maxItems" => max_items, "items" => text(max) }
        def choice(*values) = { "type" => "string", "enum" => values.flatten }
        def list(max_items, item) = { "type" => "array", "maxItems" => max_items, "items" => item }
      end
    end
  end
end
