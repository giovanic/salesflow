# `leads.read` vê só os leads de que é responsável; `leads.read_all` vê todos da organização.
# Trocar o responsável exige `leads.assign` (verificado também no serviço Crm::SaveLead).
class LeadPolicy < ApplicationPolicy
  def index? = can?("leads.read") || can?("leads.read_all")
  def show? = same_organization? && visible?
  def create? = can?("leads.manage")
  def update? = show? && can?("leads.manage")
  def destroy? = update?
  def history? = show?
  def assign? = can?("leads.assign")

  private

  def visible?
    can?("leads.read_all") || (can?("leads.read") && record.owner_id.present? && record.owner_id == context.user&.id)
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      base = super
      return base if context.can?("leads.read_all")
      return base.where(owner_id: context.user.id) if context.can?("leads.read")

      base.none
    end
  end
end
