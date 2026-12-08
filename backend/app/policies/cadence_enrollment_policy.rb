# Inscrições aparecem para quem vê o lead (LeadPolicy::Scope), na campanha e na ficha do lead.
# Pausar, retomar e encerrar: `campaigns.manage`, ou quem edita o lead (o SDR controla a cadência dos
# próprios leads pela ficha).
class CadenceEnrollmentPolicy < ApplicationPolicy
  def index? = can?("campaigns.read") || can?("campaigns.manage") || can?("leads.read") || can?("leads.read_all")
  def status? = same_organization? && (can?("campaigns.manage") || LeadPolicy.new(context, record.lead).update?)

  class Scope < ApplicationPolicy::Scope
    def resolve
      super.where(lead_id: LeadPolicy::Scope.new(context, Lead.all).resolve.select(:id))
    end
  end
end
