# Ver metas: `teams.read` ou `analytics.read`. Sem `analytics.read_team` (nem `teams.manage`), só as
# próprias e as da própria equipe. Criar, alterar, excluir e copiar: `teams.manage`.
class GoalPolicy < ApplicationPolicy
  def index? = can?("teams.read") || can?("teams.manage") || can?("analytics.read")
  def create? = can?("teams.manage")
  def update? = same_organization? && create?
  def destroy? = update?
  def copy_previous? = create?

  class Scope < ApplicationPolicy::Scope
    def resolve
      base = super
      return base if context.can?("teams.manage") || context.can?("analytics.read_team")

      me = context.user.id
      base.where(user_id: me).or(base.where(team_id: TeamMembership.where(user_id: me).select(:team_id)))
    end
  end
end
