# Integrações: tudo exige `integrations.manage`.
class ChannelAccountPolicy < ApplicationPolicy
  def index? = can?("integrations.manage")
  def show? = same_organization? && index?
  def create? = index?
  def update? = show?
  def destroy? = show?
  def test? = show?
  def sync_templates? = show?
end
