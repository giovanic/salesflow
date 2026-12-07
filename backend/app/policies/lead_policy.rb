# `leads.read` vê só os leads de que é responsável; `leads.read_all` vê todos da organização.
# O executivo responsável por uma reunião vê (sem editar) o lead dela, mesmo sem ser o dono.
# Trocar o responsável exige `leads.assign` (verificado também no serviço Crm::SaveLead).
class LeadPolicy < ApplicationPolicy
  def index? = can?("leads.read") || can?("leads.read_all")
  def show? = same_organization? && visible?
  def create? = can?("leads.manage")
  def update? = show? && editable? && can?("leads.manage")
  def destroy? = update?
  def history? = show?
  def assign? = can?("leads.assign")

  private

  def visible? = editable? || executive_of_meeting?

  def editable?
    can?("leads.read_all") || (can?("leads.read") && record.owner_id.present? && record.owner_id == context.user&.id)
  end

  def executive_of_meeting?
    return false unless can?("leads.read") || can?("meetings.read")

    Meeting.exists?(lead_id: record.id, assigned_to_id: context.user&.id)
  end

  # Leads que a pessoa pode alterar (o executivo que só vê o lead pela reunião fica de fora).
  class EditableScope < ApplicationPolicy::Scope
    def resolve
      base = super
      return base if context.can?("leads.read_all")
      return base.where(owner_id: context.user.id) if context.can?("leads.read")

      base.none
    end
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      base = super
      return base if context.can?("leads.read_all")

      scopes = []
      scopes << base.where(owner_id: context.user.id) if context.can?("leads.read")
      if context.can?("leads.read") || context.can?("meetings.read")
        scopes << base.where(id: Meeting.where(assigned_to_id: context.user.id).select(:lead_id))
      end
      scopes.reduce { |all, scope| all.or(scope) } || base.none
    end
  end
end
