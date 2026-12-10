module Llm
  # Resposta de um adaptador: a saída já parseada (Hash) e o consumo informado pelo provedor.
  Result = Data.define(:output, :model, :input_tokens, :output_tokens, :cache_read_tokens, :stop_reason)
end
