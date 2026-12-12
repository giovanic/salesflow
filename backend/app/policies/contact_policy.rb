class ContactPolicy < ApplicationPolicy
  def index? = can?("contacts.read")
  def show? = same_organization? && index?
  def create? = can?("contacts.manage")
  def update? = same_organization? && !record.anonymized? && create?
  def destroy? = update?
  def history? = show?
end
