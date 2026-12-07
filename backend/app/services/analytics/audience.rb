module Analytics
  # De quem são os números que a pessoa pode ver. Com `analytics.read_team`: toda a organização (:all),
  # uma equipe (membros atuais) ou uma pessoa. Sem ela: sempre só a própria pessoa, e os filtros de
  # equipe/pessoa pedidos são ignorados (não é erro, para a tela não quebrar).
  class Audience
    UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

    attr_reader :user_ids, :team

    def initialize(context:, team_id: nil, user_id: nil)
      me = context.user.id
      team_id = team_id.presence
      user_id = user_id.presence
      if context.can?("analytics.read_team")
        @team = Team.find(team_id) if team_id
        @user_ids = if user_id then [ member!(user_id) ]
        elsif @team then @team.team_memberships.pluck(:user_id)
        else :all
        end
        @ignored_filters = false
      else
        @user_ids = [ me ]
        @ignored_filters = team_id.present? || (user_id.present? && user_id != me)
      end
    end

    def all? = @user_ids == :all

    private

    # Pessoa de outra organização (ou id inválido) não existe aqui, como a equipe: 404, sem vazar o nome.
    def member!(user_id)
      raise ActiveRecord::RecordNotFound unless user_id.match?(UUID) && Membership.exists?(user_id: user_id)

      user_id
    end

    public

    def ignored_filters? = @ignored_filters

    def scope(relation, column) = all? ? relation : relation.where(column => @user_ids)

    # Eventos do histórico cujo dono (metadata.owner_id) está no público.
    def scope_history_owner(relation)
      return relation if all?

      relation.where("history_events.metadata->>'owner_id' IN (?)", @user_ids.presence || [ nil ])
    end
  end
end
