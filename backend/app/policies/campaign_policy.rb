# Ver campanhas e os resultados exige `campaigns.read`; criar, editar, iniciar/pausar/encerrar e adicionar
# leads, `campaigns.manage` (os leads adicionados precisam estar entre os que a pessoa vê).
class CampaignPolicy < ApplicationPolicy
  def index? = can?("campaigns.read") || can?("campaigns.manage")
  def show? = same_organization? && index?
  def create? = can?("campaigns.manage")
  def update? = same_organization? && create?
  def status? = update?
  def add_leads? = update?
  def stats? = show?
end
