module Api
  module V1
    # Logo da organização ativa, usado na assinatura dos e-mails aos contatos.
    class OrganizationLogosController < ApplicationController
      before_action :require_organization!

      def show
        authorize Current.organization
        logo = Current.organization.logo
        return head :not_found unless logo.attached?

        # O endereço muda a cada logo (`?v=`), então pode ficar em cache só no navegador da pessoa.
        expires_in 1.day, public: false
        send_data logo.download, type: "image/png", disposition: "inline"
      end

      def create = save(params.require(:file))
      def destroy = save(nil)

      private

      def save(file)
        authorize Current.organization, :update?
        render_data(OrganizationSerializer.one(Organizations::SaveLogo.call(organization: Current.organization, file: file)))
      end
    end
  end
end
