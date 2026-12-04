# Com `meetings.read` a pessoa vê as reuniões que agendou, de que é a executiva responsável ou dos
# leads de que é dona; com `leads.read_all` ou `analytics.read_team`, todas.
# Agir sobre uma reunião (editar, reagendar, reatribuir, cancelar, registrar o resultado) exige
# `meetings.manage` e ser uma dessas pessoas, ou ter `leads.read_all`.
class MeetingPolicy < ApplicationPolicy
  def index? = can?("meetings.read") || can?("meetings.manage")
  def show? = same_organization? && (sees_all? || (index? && involved?))
  def create? = can?("meetings.manage")
  def update? = same_organization? && create? && (can?("leads.read_all") || involved?)
  def status? = update?

  private

  def sees_all? = can?("leads.read_all") || can?("analytics.read_team")

  def involved?
    user_id = context.user&.id
    user_id.present? && [ record.booked_by_id, record.assigned_to_id, record.lead&.owner_id ].include?(user_id)
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      base = super
      return base if context.can?("leads.read_all") || context.can?("analytics.read_team")
      return base.none unless context.can?("meetings.read") || context.can?("meetings.manage")

      me = context.user.id
      base.where(booked_by_id: me).or(base.where(assigned_to_id: me))
        .or(base.where(lead_id: Lead.where(owner_id: me).select(:id)))
    end
  end
end
