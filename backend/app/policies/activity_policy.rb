# Atividades seguem o registro a que pertencem: ver exige ver o registro; registrar exige poder editá-lo.
# Só o autor edita ou exclui a própria atividade.
class ActivityPolicy < ApplicationPolicy
  def create? = target_policy&.update? || false
  def update? = same_organization? && record.user_id.present? && record.user_id == context.user&.id && create?
  def destroy? = update?
  # As próprias tarefas abertas (dashboard): o escopo já limita a leads visíveis.
  def mine? = can?("leads.read") || can?("leads.read_all")

  private

  def target_policy
    target = record.target
    target && Pundit.policy!(context, target)
  end

  # Atividades de leads que a pessoa não vê ficam de fora (ex.: lead de outro SDR, no histórico do contato).
  class Scope < ApplicationPolicy::Scope
    def resolve
      base = super
      visible_leads = LeadPolicy::Scope.new(context, Lead.all).resolve.select(:id)
      base.where(lead_id: nil).or(base.where(lead_id: visible_leads))
    end
  end
end
