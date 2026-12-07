module Channels
  # WhatsApp Business Cloud API (Meta), pela Graph API.
  class WhatsappCloud
    def initialize(account)
      @account = account
    end

    def test_connection
      call(:get, "/#{@account.setting(:phone_number_id)}")
      true
    end

    # Modelo aprovado (a empresa inicia a conversa) ou texto livre (dentro da janela de 24 h, conferida
    # pelo Messaging::Deliver).
    def deliver(message)
      body = { "messaging_product" => "whatsapp", "to" => message.to_address.to_s.delete("+") }
      if message.template_name.present?
        body.merge!("type" => "template", "template" => template_payload(message))
      else
        body.merge!("type" => "text", "text" => { "body" => message.body.to_s })
      end
      json = call(:post, "/#{@account.setting(:phone_number_id)}/messages", body: body)
      Result.new(provider_message_id: Array(json["messages"]).first.to_h["id"])
    end

    # Modelos aprovados da conta: [{ "name", "language", "body", "params_count" }].
    def sync_templates
      json = call(:get, "/#{@account.setting(:waba_id)}/message_templates?fields=name,language,status,components&limit=200")
      Array(json["data"]).select { |template| template["status"] == "APPROVED" }.map do |template|
        body = Array(template["components"]).find { |component| component["type"] == "BODY" }.to_h["text"].to_s
        { "name" => template["name"], "language" => template["language"], "body" => body,
          "params_count" => body.scan(/\{\{\d+\}\}/).uniq.size }
      end
    end

    private

    def template_payload(message)
      template = { "name" => message.template_name, "language" => { "code" => message.template_language.presence || "pt_BR" } }
      params = Array(message.template_params)
      if params.any?
        template["components"] = [ { "type" => "body",
                                     "parameters" => params.map { |text| { "type" => "text", "text" => text.to_s } } } ]
      end
      template
    end

    def call(method, path, body: nil)
      response = HttpClient.request(method, "#{Rails.configuration.x.whatsapp_api_url}#{path}", body: body,
        headers: { "Authorization" => "Bearer #{@account.credentials['access_token']}" })
      return response.json if response.status.between?(200, 299)

      raise_error(response)
    end

    # Graph API: 190 (token inválido/expirado) e 401/403 → credencial; 429, 5xx e 130429 (limite de taxa)
    # → temporária; o resto (número inválido, modelo inexistente, fora da janela) → permanente.
    def raise_error(response)
      error = response.json.is_a?(Hash) ? response.json["error"].to_h : {}
      code = error["code"]
      message = [ error["message"], error.dig("error_data", "details") ].compact.join(" — ").presence ||
                "Erro #{response.status} do WhatsApp"
      raise Errors::AuthFailed.new(message, code: code) if response.status.in?([ 401, 403 ]) || code == 190
      raise Errors::Transient.new(message, code: code) if response.status == 429 || response.status >= 500 || code == 130_429

      raise Errors::Permanent.new(message, code: code)
    end
  end
end
