module Api
  module V1
    # Descadastro público pelo link do e-mail (sem login). GET mostra para quem é; POST descadastra
    # (também o POST de um clique do cabeçalho List-Unsubscribe-Post, RFC 8058). Idempotente.
    class UnsubscribesController < ApplicationController
      allow_unauthenticated_access
      skip_after_action :verify_authorized
      rate_limit to: 60, within: 10.minutes, with: -> { render_rate_limited }

      def show
        target = resolve!
        ActsAsTenant.with_tenant(target.organization) do
          render_data({
            organization_name: target.organization.name, channel: target.channel, masked_address: mask(target.address),
            already: Suppression.suppressed?(target.channel, target.address)
          })
        end
      end

      def create
        target = resolve!
        ActsAsTenant.with_tenant(target.organization) do
          Current.set(organization: target.organization) do
            Privacy::Suppress.call(channel: target.channel, address: target.address, reason: "unsubscribed")
          end
        end
        render_data({ unsubscribed: true })
      end

      private

      def resolve!
        Privacy::UnsubscribeToken.resolve(params[:token]) || raise(ActiveRecord::RecordNotFound)
      end

      def mask(address)
        return if address.nil?

        if address.include?("@")
          local, domain = address.split("@", 2)
          "#{local[0, 2]}***@#{domain}"
        else
          "#{address[0, 5]}*****#{address[-2..]}"
        end
      end
    end
  end
end
