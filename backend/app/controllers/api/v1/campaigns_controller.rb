module Api
  module V1
    class CampaignsController < ApplicationController
      INCLUDES = [ { cadence: :steps }, :owner ].freeze

      before_action :require_organization!

      def index
        authorize Campaign
        scope = policy_scope(Campaign).includes(*INCLUDES).order(created_at: :desc)
        scope = scope.where(status: params[:status]) if params[:status].present?
        records, meta = paginate(scope)
        records = records.to_a
        render_data(CampaignSerializer.many(records, summaries: Campaigns::Stats.summaries(records.map(&:id))), meta: meta)
      end

      def show
        campaign = find_campaign
        authorize campaign
        render_data(serialize(campaign))
      end

      def create
        authorize Campaign
        campaign = Campaigns::Save.call(campaign: Campaign.new, attributes: campaign_params)
        render_data(serialize(campaign), status: :created)
      end

      def update
        campaign = find_campaign
        authorize campaign
        Campaigns::Save.call(campaign: campaign, attributes: campaign_params)
        render_data(serialize(campaign.reload))
      end

      def status
        campaign = find_campaign
        authorize campaign, :status?
        Campaigns::ChangeStatus.call(campaign: campaign, status: params.require(:status))
        render_data(serialize(campaign.reload))
      end

      # Prévia: quantos entram e quem fica de fora por motivo, sem gravar.
      def preview_leads = add(dry_run: true)

      def add_leads = add(dry_run: false)

      def stats
        campaign = find_campaign
        authorize campaign, :stats?
        render_data(Campaigns::Stats.call(campaign))
      end

      private

      def add(dry_run:)
        campaign = find_campaign
        authorize campaign, :add_leads?
        render_data(Campaigns::AddLeads.call(campaign: campaign, lead_ids: Array(params.require(:lead_ids)),
          scope: policy_scope(Lead), dry_run: dry_run))
      end

      def find_campaign = policy_scope(Campaign).includes(*INCLUDES).find(params[:id])

      def campaign_params = params.permit(*Campaigns::Save::ATTRIBUTES)

      def serialize(campaign)
        CampaignSerializer.one(campaign, summaries: Campaigns::Stats.summaries([ campaign.id ]))
      end
    end
  end
end
