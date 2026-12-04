class RolePolicy < ApplicationPolicy
  def index? = can?("members.read")
  def show? = same_organization? && index?
  def create? = can?("roles.manage")
  def update? = same_organization? && can?("roles.manage")
  def destroy? = update?
end
