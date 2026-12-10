# Configuração da IA: ver exige usar a IA ou configurar a organização; alterar exige `organization.manage`.
class AiSettingsPolicy < ApplicationPolicy
  def show? = can?("ai.use") || can?("organization.manage")
  def update? = can?("organization.manage")
end
