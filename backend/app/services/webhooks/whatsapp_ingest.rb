module Webhooks
  # Recebe o corpo do webhook da Cloud API: confere a assinatura (X-Hub-Signature-256 = HMAC-SHA256 do
  # corpo com o app secret), descarta eventos de outro número (metadata.phone_number_id), quebra em eventos
  # e grava cada um uma única vez (INSERT … ON CONFLICT DO NOTHING pelo id externo). Só os eventos novos vão
  # para o processamento. Devolve quantos eram novos.
  class WhatsappIngest < ApplicationService
    def initialize(account:, raw_body:, signature:, verify: true)
      @account = account
      @raw_body = raw_body.to_s
      @signature = signature.to_s
      @verify = verify
    end

    def call
      verify_signature! if @verify
      rows = events.map { |event| event.merge(common) }
      return 0 if rows.empty?

      inserted = WebhookEvent.insert_all(rows, unique_by: %i[channel_account_id external_id], returning: %i[id])
      inserted.rows.flatten.each { |id| ProcessWebhookEventJob.perform_later(@account.organization_id, id) }
      inserted.rows.size
    end

    private

    def verify_signature!
      secret = @account.credentials["app_secret"].to_s
      expected = "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', secret, @raw_body)}"
      valid = secret.present? && ActiveSupport::SecurityUtils.secure_compare(expected, @signature)
      raise InvalidSignature unless valid
    end

    def events
      payload = JSON.parse(@raw_body)
      Array(payload["entry"]).flat_map { |entry| Array(entry["changes"]) }.flat_map do |change|
        value = change["value"].to_h
        next [] unless own_number?(value)

        statuses = Array(value["statuses"]).map do |status|
          { external_id: "#{status['id']}:#{status['status']}", event_type: "status", payload: status }
        end
        messages = Array(value["messages"]).map do |message|
          { external_id: message["id"].to_s, event_type: "message", payload: message }
        end
        statuses + messages
      end.reject { |event| event[:external_id].blank? }
    rescue JSON::ParserError
      []
    end

    # Um app da Meta assina os webhooks de todos os seus números com o mesmo segredo: só vale o evento do
    # número configurado nesta conta (se a conta ainda não tem o número, aceita como antes).
    def own_number?(value)
      expected = @account.setting(:phone_number_id).to_s
      expected.blank? || value.dig("metadata", "phone_number_id").to_s == expected
    end

    def common
      now = Time.current
      { organization_id: @account.organization_id, channel_account_id: @account.id, provider: "whatsapp_cloud",
        status: "pending", received_at: now, created_at: now, updated_at: now }
    end
  end
end
