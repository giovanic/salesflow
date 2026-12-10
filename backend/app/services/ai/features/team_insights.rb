module Ai
  module Features
    # Insights da operação para o gestor: os números do período (os mesmos de /relatorios) comparados com o anterior.
    class TeamInsights < Base
      INDICATORS = (Analytics::METRIC_KEYS + %w[funil descarte reunioes]).freeze

      class << self
        def subject = nil
        def permitted_params = super + %w[from to team_id]

        def validate_params!(params)
          params = super
          Analytics::Period.parse(params.slice("from", "to"), time_zone: "UTC") # só valida; o fuso vem na montagem
          params
        end

        def authorize!(context, record)
          super
          raise Pundit::NotAuthorizedError unless context.can?("ai.insights") && context.can?("analytics.read_team")
        end

        # Guarda em params["pessoas"] o mapa P1→id do que foi enviado, para a resposta trocar pelos nomes.
        def build_context(context, _record, params)
          period = Analytics::Period.parse(params.slice("from", "to"), time_zone: context.organization.timezone)
          audience = Analytics::Audience.new(context: context, team_id: params["team_id"])
          data, people = Context::AnalyticsSnapshot.call(context, period: period, audience: audience)
          params["pessoas"] = people
          data
        end

        def schema
          item = object("texto" => text(300), "indicador" => choice(INDICATORS))
          object("destaques" => list(5, item), "atencao" => list(5, item), "recomendacoes" => list(5, item))
        end

        def instructions
          <<~TEXT
            Recurso: insights da operação. Escreva para o gestor comercial que quer entender o período e decidir onde agir.
            Os dados trazem o período pedido ("periodo"), o anterior para comparar ("anterior") e os números por pessoa ("pessoas"). As pessoas aparecem como P1, P2…; cite-as exatamente assim.
            - destaques: até 5 avanços ou números bons, sempre com a comparação ao período anterior quando houver.
            - atencao: até 5 quedas, gargalos no funil, descartes concentrados num motivo, pessoas abaixo da meta ou da média.
            - recomendacoes: até 5 ações concretas para o gestor, ligadas ao que aparece em destaques e atenção.
            - texto: até 300 caracteres, com os números que sustentam a frase.
            - indicador: o número a que o item se refere (uma das chaves de "totais", ou "funil", "descarte" ou "reunioes").
            Se o período tem poucos dados, diga isso em vez de tirar conclusões.
          TEXT
        end
      end
    end
  end
end
