module Api
  module V1
    class TeamsController < ApplicationController
      INCLUDES = [ :manager, :organization, { team_memberships: :user } ].freeze

      before_action :require_organization!

      def index
        authorize Team
        teams = policy_scope(Team).includes(*INCLUDES).order(Arel.sql("lower(teams.name)"))
        render_data(TeamSerializer.many(teams, statuses: statuses))
      end

      def show
        team = find_team
        authorize team
        render_data(TeamSerializer.one(team, statuses: statuses))
      end

      def create
        authorize Team
        team = Teams::Save.call(team: Team.new, attributes: team_params)
        render_data(TeamSerializer.one(team.reload, statuses: statuses), status: :created)
      end

      def update
        team = find_team
        authorize team
        Teams::Save.call(team: team, attributes: team_params)
        render_data(TeamSerializer.one(team.reload, statuses: statuses))
      end

      def destroy
        team = find_team
        authorize team
        Teams::Destroy.call(team: team)
        head :no_content
      end

      private

      def find_team = policy_scope(Team).includes(*INCLUDES).find(params[:id])

      def team_params
        params.permit(*Teams::Save::ATTRIBUTES, :default, members: %i[user_id receives_leads])
      end

      def statuses = Membership.pluck(:user_id, :status).to_h
    end
  end
end
