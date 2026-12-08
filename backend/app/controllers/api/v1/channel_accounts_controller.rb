module Api
  module V1
    class ChannelAccountsController < ApplicationController
      before_action :require_organization!

      def index
        authorize ChannelAccount
        accounts = policy_scope(ChannelAccount).includes(:user).order(:channel, :name)
        render_data(ChannelAccountSerializer.many(accounts))
      end

      def show
        account = find_account
        authorize account
        render_data(ChannelAccountSerializer.one(account))
      end

      def create
        authorize ChannelAccount
        account = Channels::SaveAccount.call(account: ChannelAccount.new, attributes: account_params)
        render_data(ChannelAccountSerializer.one(account), status: :created)
      end

      def update
        account = find_account
        authorize account
        Channels::SaveAccount.call(account: account, attributes: account_params)
        render_data(ChannelAccountSerializer.one(account.reload))
      end

      def destroy
        account = find_account
        authorize account
        account.transaction do
          AuditLog.record!("channel_account.destroyed", auditable: account,
            changeset: { "name" => [ account.name, nil ], "provider" => [ account.provider, nil ] })
          account.destroy!
        end
        head :no_content
      end

      def test
        account = find_account
        authorize account
        Channels::TestConnection.call(account: account)
        render_data(ChannelAccountSerializer.one(account.reload))
      end

      def sync_templates
        account = find_account
        authorize account
        Channels::SyncTemplates.call(account: account)
        render_data(ChannelAccountSerializer.one(account.reload))
      end

      private

      def find_account = policy_scope(ChannelAccount).includes(:user).find(params[:id])

      def account_params
        params.permit(*Channels::SaveAccount::ATTRIBUTES, *Channels::SaveAccount::SECRETS,
          settings: Channels::SaveAccount::SETTINGS)
      end
    end
  end
end
