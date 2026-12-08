module Ai
  module Context
    # Números da operação para os insights (spec §3): totais, funil, conversões, descartes e reuniões, e a produtividade
    # por pessoa, no período pedido e no anterior (o mês anterior, ou o mesmo número de dias logo antes). As pessoas vão
    # como "P1", "P2"… em ordem de nome; o mapa { "P1" => user_id } volta junto para a resposta trocar pelos nomes.
    # Nenhum dado de lead, nome ou e-mail de pessoa.
    module AnalyticsSnapshot
      REASON_MAX = 200

      module_function

      def call(_context, period:, audience:)
        previous = previous_period(period)
        rows = Analytics::Productivity.call(period: period, audience: audience)
        before = Analytics::Productivity.call(period: previous, audience: audience).index_by { _1[:user][:id] }
        people = (rows.map { _1[:user] } + before.values.map { _1[:user] }).uniq { _1[:id] }
          .sort_by { [ _1[:name].downcase, _1[:id] ] }
        labels = people.each_with_index.to_h { |user, index| [ user[:id], "P#{index + 1}" ] }
        current = rows.index_by { _1[:user][:id] }

        data = {
          "equipe" => audience.team&.name || "organização inteira",
          "periodo" => summary(period, audience),
          "anterior" => summary(previous, audience),
          "pessoas" => people.map { |user| person(labels[user[:id]], current[user[:id]], before[user[:id]]) }
        }
        [ data, labels.invert ]
      end

      def previous_period(period)
        if period.month?
          from = period.from.prev_month
          return Analytics::Period.new(from: from, to: from.end_of_month, time_zone: period.time_zone)
        end

        days = (period.to - period.from).to_i + 1
        Analytics::Period.new(from: period.from - days, to: period.from - 1, time_zone: period.time_zone)
      end

      def summary(period, audience)
        data = Analytics::Summary.call(period: period, audience: audience)
        {
          "inicio" => period.from.iso8601, "fim" => period.to.iso8601, "dias" => (period.to - period.from).to_i + 1,
          "totais" => data[:totals],
          "funil" => data[:funnel].map { { "etapa" => _1[:stage][:name], "tipo" => _1[:stage][:kind], "leads" => _1[:count], "valor" => _1[:value] } },
          "convertidos" => data[:converted], "descartados" => data[:lost],
          "motivos_descarte" => data[:lost_reasons].map { { "motivo" => Scrub.text(_1[:reason], REASON_MAX), "leads" => _1[:count] } },
          "reunioes" => data[:meetings]
        }
      end

      def person(label, row, previous)
        {
          "pessoa" => label, "equipe" => row&.dig(:team, :name) || previous&.dig(:team, :name),
          "indicadores" => row&.fetch(:metrics) || {}, "indicadores_anterior" => previous&.fetch(:metrics) || {},
          "metas" => (row&.fetch(:goals) || []).map { { "indicador" => _1[:metric], "meta" => _1[:target], "realizado" => _1[:progress] } }
        }
      end
    end
  end
end
