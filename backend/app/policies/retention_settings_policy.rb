# Prazos de retenção (LGPD): ver e alterar exigem `privacy.manage`.
class RetentionSettingsPolicy < ApplicationPolicy
  def show? = can?("privacy.manage")
  def update? = show?
end
