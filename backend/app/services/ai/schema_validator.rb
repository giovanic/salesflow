module Ai
  # Validador do subconjunto de JSON Schema usado nos recursos de IA (sem gem): type (com união, ex.
  # ["string", "null"]), required, properties, additionalProperties: false, enum, maxLength, maxItems,
  # minimum, maximum e items. Devolve a lista de erros no formato "caminho: regra".
  module SchemaValidator
    TYPES = {
      "object" => ->(v) { v.is_a?(Hash) }, "array" => ->(v) { v.is_a?(Array) }, "string" => ->(v) { v.is_a?(String) },
      "integer" => ->(v) { v.is_a?(Integer) }, "number" => ->(v) { v.is_a?(Numeric) },
      "boolean" => ->(v) { [ true, false ].include?(v) }, "null" => lambda(&:nil?)
    }.freeze

    module_function

    def errors(schema, data, path = "$")
      types = Array(schema["type"])
      return [ "#{path}: type" ] if types.any? && types.none? { |type| TYPES.fetch(type).call(data) }
      return [] if data.nil?

      errors = []
      errors << "#{path}: enum" if schema["enum"] && !schema["enum"].include?(data)
      errors << "#{path}: maxLength" if schema["maxLength"] && data.is_a?(String) && data.length > schema["maxLength"]
      errors << "#{path}: minimum" if schema["minimum"] && data.is_a?(Numeric) && data < schema["minimum"]
      errors << "#{path}: maximum" if schema["maximum"] && data.is_a?(Numeric) && data > schema["maximum"]
      errors.concat(object_errors(schema, data, path)) if data.is_a?(Hash)
      errors.concat(array_errors(schema, data, path)) if data.is_a?(Array)
      errors
    end

    def object_errors(schema, data, path)
      properties = schema["properties"] || {}
      errors = Array(schema["required"]).reject { |key| data.key?(key) }.map { |key| "#{child(path, key)}: obrigatório" }
      if schema["additionalProperties"] == false
        errors.concat((data.keys - properties.keys).map { |key| "#{child(path, key)}: não permitido" })
      end
      properties.each { |key, sub| errors.concat(errors(sub, data[key], child(path, key))) if data.key?(key) }
      errors
    end

    def array_errors(schema, data, path)
      errors = []
      errors << "#{path}: maxItems" if schema["maxItems"] && data.size > schema["maxItems"]
      data.each_with_index { |item, index| errors.concat(errors(schema["items"], item, "#{path}[#{index}]")) } if schema["items"]
      errors
    end

    def child(path, key) = path == "$" ? key.to_s : "#{path}.#{key}"

    # Esquema para o provedor: a saída estruturada não aceita limites de tamanho e de faixa, então eles viram
    # texto na descrição (como fazem as SDKs). A validação completa continua aqui, com `errors`.
    def provider_schema(schema)
      return schema unless schema.is_a?(Hash)

      notes = []
      notes << "Até #{schema['maxLength']} caracteres." if schema["maxLength"]
      notes << "Até #{schema['maxItems']} itens." if schema["maxItems"]
      notes << "De #{schema['minimum']} a #{schema['maximum']}." if schema["minimum"] && schema["maximum"]
      result = schema.except("maxLength", "maxItems", "minimum", "maximum")
      result["properties"] = result["properties"].transform_values { |sub| provider_schema(sub) } if result["properties"]
      result["items"] = provider_schema(result["items"]) if result["items"]
      result["description"] = [ result["description"], *notes ].compact.join(" ") if notes.any?
      result
    end
  end
end
