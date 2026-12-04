# Filtros da lista de reuniões. `from`/`to` são datas (inclusivas) no fuso da organização, sobre o horário
# da reunião; `upcoming=1` traz as agendadas a partir do início de hoje (as de hoje que já começaram ainda
# esperam resultado), da mais próxima para a mais distante.
class MeetingsQuery < Crm::BaseQuery
  FILTERS = %i[from to status booked_by_id assigned_to_id lead_id upcoming].freeze

  def call
    scope = @scope
    zone = ActiveSupport::TimeZone[Current.organization&.timezone || "America/Sao_Paulo"]
    if (from = date(:from))
      scope = scope.where(meetings: { scheduled_at: zone.local(from.year, from.month, from.day).. })
    end
    if (to = date(:to))
      scope = scope.where(meetings: { scheduled_at: ...zone.local(to.year, to.month, to.day) + 1.day })
    end
    scope = scope.where(status: filters[:status]) if Meeting::STATUSES.include?(filters[:status])
    %i[booked_by_id assigned_to_id lead_id].each do |column|
      scope = where_id(scope, column, filters[column]) if filters[column]
    end
    if filters[:upcoming]
      return scope.where(status: "scheduled", scheduled_at: zone.now.beginning_of_day..).order(:scheduled_at, :id)
    end

    scope.order(scheduled_at: :desc, id: :desc)
  end

  private

  def date(key)
    Date.iso8601(filters[key].to_s) if filters[key]
  rescue Date::Error
    nil
  end
end
