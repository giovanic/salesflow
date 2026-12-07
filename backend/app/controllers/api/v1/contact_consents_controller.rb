module Api
  module V1
    # PUT /contacts/:contact_id/consents/:channel — quem edita o contato registra o consentimento do canal.
    class ContactConsentsController < ApplicationController
      before_action :require_organization!

      def update
        contact = policy_scope(Contact).find(params[:contact_id])
        authorize contact, :update?
        unless ContactConsent::CHANNELS.include?(params[:channel])
          raise ApplicationError::BusinessRule, "Canal inválido"
        end

        consent = Privacy::RecordConsent.call(contact: contact, channel: params[:channel],
          status: params.require(:status), source: params[:source])
        render_data(ContactConsentSerializer.one(consent))
      end
    end
  end
end
