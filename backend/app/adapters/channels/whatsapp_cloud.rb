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

    private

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
