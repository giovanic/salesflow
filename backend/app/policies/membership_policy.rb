class MembershipPolicy < ApplicationPolicy
  def index? = can?("members.read")
  def update? = same_organization? && can?("members.manage")
  def destroy? = update?
end
