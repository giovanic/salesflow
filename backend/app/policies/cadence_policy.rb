# Ver cadências exige `campaigns.read`; criar, editar, duplicar e excluir, `campaigns.manage`.
class CadencePolicy < ApplicationPolicy
  def index? = can?("campaigns.read") || can?("campaigns.manage")
  def show? = same_organization? && index?
  def create? = can?("campaigns.manage")
  def update? = same_organization? && create?
  def destroy? = update?
  def duplicate? = update?
  def preview? = show?
end
