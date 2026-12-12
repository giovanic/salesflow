# Incidentes de segurança (LGPD): tudo exige `privacy.manage`.
class PrivacyIncidentPolicy < ApplicationPolicy
  def index? = can?("privacy.manage")
  def create? = index?
  def show? = same_organization? && index?
  def update? = show?
end
