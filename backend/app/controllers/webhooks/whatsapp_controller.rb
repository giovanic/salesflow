module Webhooks
  # Webhook da WhatsApp Cloud API: GET para a verificação da Meta, POST com os eventos. Sem sessão: a conta
  # (e a organização) vêm do token da URL; o POST só é aceito com a assinatura do app secret da conta.
  class WhatsappController < ActionController::API
    rate_limit to: 600, within: 1.minute, with: -> { head :too_many_requests }

    before_action :find_account

    def verify
      valid = params["hub.mode"] == "subscribe" &&
              ActiveSupport::SecurityUtils.secure_compare(params["hub.verify_token"].to_s, @account.verify_token)
      return head :forbidden unless valid

      render plain: params["hub.challenge"].to_s
    end

    def receive
      return head :ok unless @account.active? || @account.status == "error"

      ActsAsTenant.with_tenant(@account.organization) do
        WhatsappIngest.call(account: @account, raw_body: request.raw_post,
          signature: request.headers["X-Hub-Signature-256"])
      end
      head :ok
    rescue InvalidSignature
      head :unauthorized
    end

    private

    def find_account
      @account = ActsAsTenant.without_tenant do
        ChannelAccount.find_by(webhook_token: params[:token].to_s, provider: "whatsapp_cloud")
      end
      head :not_found if @account.nil?
    end
  end
end
