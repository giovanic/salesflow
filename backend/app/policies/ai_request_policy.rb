# Pedidos de IA são pessoais: cada um vê, avalia e marca como usados só os próprios. Pedir exige `ai.use`
# (e cada recurso confere a visibilidade do registro e as permissões extras dele).
class AiRequestPolicy < ApplicationPolicy
  def index? = can?("ai.use")
  def create? = can?("ai.use")
  def show? = same_organization? && record.user_id == context.user&.id
  def feedback? = show?
  def applied? = show?

  class Scope < ApplicationPolicy::Scope
    def resolve = super.where(user_id: context.user&.id)
  end
end
