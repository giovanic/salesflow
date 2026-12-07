# Lista de supressão: ver, incluir e remover exigem `privacy.manage`.
class SuppressionPolicy < ApplicationPolicy
  def index? = can?("privacy.manage")
  def create? = index?
  def destroy? = same_organization? && index?
end
