# Indicadores (sem registro: `authorize :analytics, :acao?`). O escopo dos números — só os próprios ou
# os de toda a organização — é decidido por Analytics::Audience.
class AnalyticsPolicy < ApplicationPolicy
  def metrics? = can?("analytics.read") || can?("teams.read") || can?("teams.manage")
  def summary? = can?("analytics.read")
  def productivity? = summary?
end
