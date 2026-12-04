module Teams
  # Cria ou altera uma equipe. `members` (quando presente) substitui a lista inteira;
  # `default` liga ou desliga a equipe como padrão da organização (destino da distribuição automática).
  class Save < ApplicationService
    ATTRIBUTES = %i[name description manager_id auto_assign].freeze

    def initialize(team:, attributes:)
      @team = team
      @attributes = attributes.to_h.deep_symbolize_keys
    end

    def call
      new_record = @team.new_record?
      @team.assign_attributes(@attributes.slice(*ATTRIBUTES))
      changes = @team.changes.slice(*ATTRIBUTES.map(&:to_s))

      transaction do
        @team.save!
        changes["members"] = replace_members! if @attributes.key?(:members)
        changes["default"] = change_default! if @attributes.key?(:default)
        AuditLog.record!(new_record ? "team.created" : "team.updated", auditable: @team, changeset: changes.compact)
      end
      @team
    end

    private

    # Devolve [antes, depois] (ids ordenados) ou nil se nada mudou.
    def replace_members!
      wanted = Array(@attributes[:members]).to_h do |member|
        [ member[:user_id].to_s, ActiveModel::Type::Boolean.new.cast(member.fetch(:receives_leads, true)) ]
      end
      current = @team.team_memberships.to_a
      before = current.map(&:user_id).sort

      current.each do |membership|
        next membership.destroy! unless wanted.key?(membership.user_id)

        membership.update!(receives_leads: wanted[membership.user_id])
      end
      (wanted.keys - before).each do |user_id|
        @team.team_memberships.create!(user_id: user_id, receives_leads: wanted[user_id])
      end
      @team.team_memberships.reset

      after = wanted.keys.sort
      [ before, after ] unless before == after
    end

    def change_default!
      organization = @team.organization
      was_default = organization.default_team_id == @team.id
      make_default = ActiveModel::Type::Boolean.new.cast(@attributes[:default])
      return if was_default == make_default

      organization.update!(default_team_id: make_default ? @team.id : nil)
      [ was_default, make_default ]
    end
  end
end
