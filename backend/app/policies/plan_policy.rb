# Plano e uso da organização. Trocar de plano é com o time do SalesFlow, fora da API.
class PlanPolicy < ApplicationPolicy
  def show? = can?("billing.manage")
end
