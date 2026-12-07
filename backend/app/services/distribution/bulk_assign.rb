module Distribution
  # Atribui vários leads de uma vez: a uma pessoa (`owner_id`) ou repartidos entre os membros
  # elegíveis de uma equipe (`team_id`), seguindo o ponteiro do rodízio. Tudo numa transação.
  # `leads` já vem filtrado pelo escopo de quem pede.
  class BulkAssign < ApplicationService
    MAX_LEADS = 500

    def initialize(leads:, lead_ids:, owner_id: nil, team_id: nil)
      @leads = leads
      @lead_ids = Array(lead_ids).map(&:to_s).uniq
      @owner_id = owner_id.presence
      @team_id = team_id.presence
    end

    def call
      validate!
      transaction do
        records = load_leads
        owners = @team_id ? team_owners(records.size) : [ @owner_id ] * records.size
        changed = records.zip(owners).filter_map do |lead, owner_id|
          next if lead.owner_id == owner_id

          lead.assignment_via = "bulk_assign"
          lead.update!(owner_id: owner_id)
          lead
        end
        AuditLog.record!("leads.bulk_assigned",
          metadata: { count: changed.size, owner_id: @owner_id, team_id: @team_id }.compact)
        { assigned: changed.size, by_owner: summary(changed) }
      end
    end

    private

    def validate!
      invalid!(:lead_ids, "deve ter ao menos um lead") if @lead_ids.empty?
      invalid!(:lead_ids, "aceita no máximo #{MAX_LEADS} leads por vez") if @lead_ids.size > MAX_LEADS
      invalid!(:base, "informe uma pessoa ou uma equipe (não as duas)") unless @owner_id.nil? ^ @team_id.nil?
      return unless @owner_id && !Membership.active.exists?(user_id: @owner_id)

      invalid!(:owner_id, "precisa ser um membro ativo da organização")
    end

    # Id de fora do escopo (outra organização ou lead que a pessoa não vê) derruba o lote inteiro.
    def load_leads
      records = @leads.where(id: @lead_ids).order(:created_at, :id).lock.to_a
      raise ActiveRecord::RecordNotFound if records.size != @lead_ids.size

      records
    end

    def team_owners(count)
      team = Team.find(@team_id)
      team.lock!
      owners = RoundRobin.take(team, count)
      raise ApplicationError::BusinessRule, "A equipe não tem ninguém recebendo leads" if owners.empty?

      owners
    end

    def summary(changed)
      names = User.where(id: changed.map(&:owner_id).uniq).pluck(:id, :name).to_h
      changed.group_by(&:owner_id).map { |user_id, leads| { user_id: user_id, name: names[user_id], count: leads.size } }
    end

    def invalid!(field, message)
      raise ApplicationError.new(message.upcase_first, code: "validation_failed", details: { field => [ message ] })
    end
  end
end
