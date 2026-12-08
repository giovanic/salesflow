# Caixa de entrada (spec §7). Ver exige `inbox.read`, e a visibilidade é a do lead (LeadPolicy::Scope);
# conversa sem lead, só para quem tem `leads.read_all`. Fechar/reabrir exige `inbox.reply`; responder,
# `inbox.reply` e poder editar o lead (sem lead, `leads.read_all`).
class ConversationPolicy < ApplicationPolicy
  def index? = can?("inbox.read")
  def show? = same_organization? && index? && visible?
  def status? = show? && can?("inbox.reply")
  def reply? = status? && (record.lead ? LeadPolicy.new(context, record.lead).update? : can?("leads.read_all"))
  def simulate? = reply?

  private

  def visible?
    return can?("leads.read_all") if record.lead_id.nil?

    LeadPolicy::Scope.new(context, Lead.where(id: record.lead_id)).resolve.exists?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      base = super
      return base.none unless context.can?("inbox.read")
      return base if context.can?("leads.read_all")

      base.where(lead_id: LeadPolicy::Scope.new(context, Lead.all).resolve.select(:id))
    end
  end
end
