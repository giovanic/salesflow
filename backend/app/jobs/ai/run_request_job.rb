module Ai
  # Processa um pedido de IA na fila `ai`, no tenant do pedido.
  class RunRequestJob < TenantJob
    queue_as :ai

    def perform(_organization_id, request_id)
      RunRequest.call(AiRequest.find(request_id))
    end
  end
end
