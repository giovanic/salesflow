module Goals
  # Copia para o período (`period`, `starts_on`) as metas do período anterior que ainda não existem
  # nele. Metas de quem deixou a organização ficam de fora. Devolve quantas foram criadas.
  class CopyPrevious < ApplicationService
    def initialize(period:, starts_on:)
      @period = period.to_s
      @starts_on = starts_on
    end

    def call
      template = Goal.new(period: @period, starts_on: @starts_on)
      template.validate
      if template.errors[:period].any? || template.errors[:starts_on].any?
        raise ApplicationError.new("Período inválido", code: "validation_failed",
          details: template.errors.to_hash.slice(:period, :starts_on))
      end

      previous = @period == "week" ? @starts_on - 7 : @starts_on.prev_month
      transaction do
        Goal.where(period: @period, starts_on: previous).count do |goal|
          copy = Goal.new(goal.slice(:metric, :target, :user_id, :team_id).merge(period: @period, starts_on: @starts_on,
            created_by: Current.user))
          copy.save
        end
      end
    end
  end
end
