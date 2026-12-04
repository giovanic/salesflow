# Ver equipes exige `teams.read`; criar, editar e excluir, `teams.manage`.
class TeamPolicy < ApplicationPolicy
  def index? = can?("teams.read") || can?("teams.manage")
  def show? = same_organization? && index?
  def create? = can?("teams.manage")
  def update? = same_organization? && create?
  def destroy? = update?
end
