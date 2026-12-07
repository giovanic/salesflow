module Api
  module V1
    # Modelos aprovados da conta padrão de WhatsApp (sincronizados em Integrações).
    class WhatsappTemplatesController < ApplicationController
      before_action :require_organization!

      def index
        authorize :whatsapp_template, :index?
        account = ChannelAccount.whatsapp.find_by(default: true) || ChannelAccount.whatsapp.order(:created_at).first
        render_data(Array(account&.settings.to_h&.fetch("templates", nil)))
      end
    end
  end
end
