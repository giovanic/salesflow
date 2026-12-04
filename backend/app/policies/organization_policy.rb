class OrganizationPolicy < ApplicationPolicy
  # Qualquer usuário autenticado pode criar uma organização (e vira proprietário dela).
  def create? = context.user.present?
  def show? = context.organization&.id == record.id
  def update? = show? && can?("organization.manage")
end
