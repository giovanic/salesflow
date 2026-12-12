module Api
  module V1
    # Plano da organização, quanto já foi usado e o catálogo para comparar.
    class PlansController < ApplicationController
      before_action :require_organization!

      def show
        authorize :plan, :show?
        limits = Plans::Limits.new(Current.organization)
        render_data({
          current: limits.plan.to_h,
          usage: limits.usage,
          plans: Plan.offered_to(limits.plan).map(&:to_h)
        })
      end
    end
  end
end
