# Entrega uma mensagem do outbox. Pode rodar mais de uma vez para a mesma mensagem (varredura, retry do
# Sidekiq): Messaging::Deliver reivindica a mensagem antes de enviar, então só uma execução entrega.
class DeliverMessageJob < TenantJob
  queue_as :communications

  def perform(_organization_id, message_id)
    message = Message.find_by(id: message_id)
    Messaging::Deliver.call(message: message) if message
  end
end
