module Api
  module V1
    class GoalsController < ApplicationController
      before_action :require_organization!

      # GET /goals?period=month&starts_on=2026-12-01 (padrão: mês atual no fuso da organização).
      def index
        authorize Goal
        goals = policy_scope(Goal).where(period: period, starts_on: starts_on).includes(:user, :team)
          .order(:created_at, :id)
        progress = Analytics::GoalProgress.call(goals, time_zone: Current.organization.timezone)
        render_data(GoalSerializer.many(goals, progress: progress))
      end

      def create
        authorize Goal
        goal = Goals::Save.call(goal: Goal.new, attributes: params.permit(*Goals::Save::CREATE_ATTRIBUTES))
        render_data(GoalSerializer.one(goal), status: :created)
      end

      def update
        goal = find_goal
        authorize goal
        Goals::Save.call(goal: goal, attributes: params.permit(*Goals::Save::UPDATE_ATTRIBUTES))
        render_data(GoalSerializer.one(goal))
      end

      def destroy
        goal = find_goal
        authorize goal
        goal.destroy!
        head :no_content
      end

      def copy_previous
        authorize Goal
        copied = Goals::CopyPrevious.call(period: period, starts_on: starts_on)
        render_data({ copied: copied })
      end

      private

      def find_goal = policy_scope(Goal).includes(:user, :team).find(params[:id])

      def period = Goal::PERIODS.include?(params[:period]) ? params[:period] : "month"

      def starts_on
        return Date.iso8601(params[:starts_on].to_s) if params[:starts_on].present?

        today = Time.current.in_time_zone(Current.organization.timezone).to_date
        period == "week" ? today.beginning_of_week : today.beginning_of_month
      rescue Date::Error
        raise ApplicationError.new("Data inválida", code: "validation_failed",
          details: { starts_on: [ "não é uma data válida (AAAA-MM-DD)" ] })
      end
    end
  end
end
