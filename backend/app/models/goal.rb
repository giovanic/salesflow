# Meta de um indicador (Analytics::METRICS) para uma pessoa ou uma equipe, numa semana (começa na
# segunda) ou num mês (começa no dia 1). O progresso é calculado na hora (Analytics::GoalProgress).
class Goal < ApplicationRecord
  PERIODS = %w[week month].freeze

  acts_as_tenant :organization

  belongs_to :user, optional: true
  belongs_to :team, optional: true
  belongs_to :created_by, class_name: "User", optional: true

  validates :metric, inclusion: { in: Analytics::METRIC_KEYS }
  validates :period, inclusion: { in: PERIODS }
  validates :starts_on, presence: true
  validates :target, numericality: { only_integer: true, greater_than: 0, less_than: 1_000_000 }
  validate :single_target
  validate :period_start
  validate :user_is_active_member, if: -> { user_id.present? && will_save_change_to_user_id? }
  validate :team_in_same_organization
  validate :unique_per_target

  def target_id = user_id || team_id

  private

  def single_target
    errors.add(:base, "Escolha uma pessoa ou uma equipe (não as duas)") unless user_id.nil? ^ team_id.nil?
  end

  def period_start
    return if starts_on.nil?

    errors.add(:starts_on, "deve ser uma segunda-feira") if period == "week" && !starts_on.monday?
    errors.add(:starts_on, "deve ser o dia 1 do mês") if period == "month" && starts_on.day != 1
  end

  def user_is_active_member
    errors.add(:user, "precisa ser um membro ativo da organização") unless Membership.active.exists?(user_id: user_id)
  end

  def team_in_same_organization
    errors.add(:team, "não pertence a esta organização") if team && team.organization_id != organization_id
  end

  def unique_per_target
    return if target_id.nil?

    duplicate = Goal.where(user_id: user_id, team_id: team_id, metric: metric, period: period, starts_on: starts_on)
      .where.not(id: id).exists?
    errors.add(:metric, "já tem meta para este período") if duplicate
  end
end
