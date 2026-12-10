# Consumo da IA: quem usa a IA vê o próprio; `organization.manage` ou `analytics.read_team` veem a organização.
class AiUsagePolicy < ApplicationPolicy
  def show? = can?("ai.use") || can?("organization.manage")
  def organization? = can?("organization.manage") || can?("analytics.read_team")
end
