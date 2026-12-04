class TagPolicy < ApplicationPolicy
  READ_PERMISSIONS = %w[companies.read contacts.read leads.read leads.read_all].freeze

  def index? = READ_PERMISSIONS.any? { |permission| can?(permission) }
  def create? = can?("crm.configure")
  def update? = same_organization? && create?
  def destroy? = update?
end
