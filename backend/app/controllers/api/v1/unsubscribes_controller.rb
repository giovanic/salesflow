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
          address = Privacy::Eligibility.address_for(target.contact, target.channel)
          render_data({
            organization_name: target.organization.name, channel: target.channel, masked_address: mask(address),
            already: Suppression.suppressed?(target.channel, address)
          })
        end
      end

      def create
        target = resolve!
        ActsAsTenant.with_tenant(target.organization) do
          Current.set(organization: target.organization) do
            address = Privacy::Eligibility.address_for(target.contact, target.channel)
            Privacy::Suppress.call(channel: target.channel, address: address, reason: "unsubscribed") if address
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
