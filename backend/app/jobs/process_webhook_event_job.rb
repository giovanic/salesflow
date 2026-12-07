# Processa um evento de webhook gravado. Repetir é seguro: o evento é reivindicado uma única vez.
class ProcessWebhookEventJob < TenantJob
  queue_as :webhooks

  def perform(_organization_id, event_id)
    event = WebhookEvent.find_by(id: event_id)
    Webhooks::WhatsappProcess.call(event: event) if event
  end
end
