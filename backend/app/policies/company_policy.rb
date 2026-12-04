class CompanyPolicy < ApplicationPolicy
  def index? = can?("companies.read")
  def show? = same_organization? && index?
  def create? = can?("companies.manage")
  def update? = same_organization? && create?
  def destroy? = update?
  def history? = show?
end
