module Llm
  # Provedor simulado: saídas determinísticas montadas do contexto em `<dados>`, sem rede e sem custo.
  # Usado em desenvolvimento sem chave, nos testes, no E2E e nos seeds.
  # Gatilhos no texto do pedido: [sandbox:falha], [sandbox:recusa], [sandbox:invalido].
  class Sandbox
    def generate(feature:, system:, input:, schema:, max_tokens:, effort:) # rubocop:disable Lint/UnusedMethodArgument
      raise Errors::Unavailable, "sandbox: falha simulada" if input.include?("[sandbox:falha]")
      raise Errors::Refused, "sandbox: recusa simulada" if input.include?("[sandbox:recusa]")

      output = input.include?("[sandbox:invalido]") ? {} : Outputs.new(context_from(input)).public_send(feature)
      Result.new(output: output, model: "sandbox", input_tokens: (system.bytesize + input.bytesize) / 4,
        output_tokens: 200, cache_read_tokens: 0, stop_reason: "end_turn")
    end

    private

    def context_from(input)
      json = input[%r{<dados>\s*(.*?)\s*</dados>}m, 1]
      json ? JSON.parse(json) : {}
    rescue JSON::ParserError
      {}
    end

    # Uma saída por recurso, sempre dentro do esquema do recurso.
    class Outputs
      def initialize(context)
        @context = context.is_a?(Hash) ? context : {}
        @lead_context = @context["lead"].is_a?(Hash) && @context["lead"].key?("lead") ? @context["lead"] : @context
      end

      def lead_summary
        {
          "resumo" => "#{who} está na etapa #{stage}. #{count(activities, 'atividade', 'atividades')} e " \
                      "#{count(messages, 'mensagem', 'mensagens')} registradas.",
          "pontos" => [ "Cargo: #{contact['cargo'] || 'não informado'}", "Dias na etapa: #{lead['dias_na_etapa'] || 0}" ],
          "temperatura" => last_inbound? ? "quente" : (activities.any? ? "morno" : "frio"),
          "lacunas" => [ "Orçamento disponível", "Quem decide a compra" ]
        }
      end

      def next_action
        action = if last_inbound? then "meeting"
        elsif stale? then "call"
        else "email"
        end
        {
          "acao" => action, "titulo" => ACTION_TITLES.fetch(action) % { nome: first_name },
          "motivo" => last_inbound? ? "O contato respondeu e está esperando um retorno." : "Sem contato recente com o lead.",
          "quando" => "hoje",
          "rascunho" => action == "email" ? "Olá, #{first_name}! Podemos conversar 15 minutos esta semana?" : nil,
          "etapa_sugerida" => nil
        }
      end

      def qualification
        criteria = %w[orcamento autoridade necessidade prazo].map do |criterion|
          { "criterio" => criterion, "situacao" => criterion == "necessidade" && messages.any? ? "parcial" : "desconhecido",
            "evidencia" => criterion == "necessidade" && messages.any? ? "O contato trocou mensagens sobre o assunto." : "Sem informação no histórico." }
        end
        { "criterios" => criteria, "nota" => messages.any? ? 45 : 20,
          "resumo" => "Qualificação inicial de #{who} com base no histórico.",
          "perguntas" => [ "Qual o orçamento previsto?", "Quem participa da decisão?", "Para quando precisam da solução?" ] }
      end

      def conversation_analysis
        text = messages.select { |m| m["direcao"] == "recebida" }.map { |m| m["corpo"].to_s }.join(" ")
        intent = if text.match?(/sair|parar|descadastr|n[ãa]o quero/i) then "pediu_para_sair"
        elsif text.include?("?") then "pediu_informacao"
        elsif text.present? then "interessado"
        else "outro"
        end
        { "intencao" => intent, "sentimento" => intent == "pediu_para_sair" ? "negativo" : "neutro", "objecoes" => [],
          "resumo" => "Conversa com #{count(messages, 'mensagem', 'mensagens')}.",
          "proximo_passo" => intent == "pediu_para_sair" ? "Registrar o descadastro do contato." : "Responder ainda hoje." }
      end

      def reply_draft
        subject = @context.dig("conversa", "assunto")
        email = @context.dig("conversa", "canal") != "whatsapp"
        { "assunto" => email ? "Re: #{subject.presence || 'nossa conversa'}" : nil,
          "corpo" => "Olá, #{first_name}! Obrigado pelo retorno. Podemos marcar uma conversa rápida esta semana?" }
      end

      def cadence_step_draft
        { "assunto" => "{{empresa.nome}}: uma ideia rápida",
          "corpo" => "Olá, {{contato.primeiro_nome}}!\n\nVi que vocês estão crescendo e queria mostrar como outras " \
                     "equipes organizaram a prospecção.\n\n{{remetente.assinatura}}" }
      end

      def meeting_prep
        { "contexto" => "Reunião com #{who}, hoje na etapa #{stage}.",
          "dores" => [ "Organizar a prospecção" ], "historico" => activities.first(3).map { |a| a["assunto"].to_s },
          "perguntas" => [ "Como fazem a prospecção hoje?", "Quem mais participa da decisão?" ],
          "riscos" => [ "Orçamento ainda não confirmado" ], "objetivo_sugerido" => "Confirmar a dor e o próximo passo." }
      end

      def team_insights
        item = ->(text) { { "texto" => text, "indicador" => "funil" } }
        { "destaques" => [ item.("O funil do período avançou em relação ao anterior.") ],
          "atencao" => [ item.("P1 tem menos atividades que a média da equipe.") ],
          "recomendacoes" => [ item.("Revisar os leads parados há mais de 7 dias.") ] }
      end

      private

      ACTION_TITLES = { "meeting" => "Agendar reunião com %{nome}", "call" => "Ligar para %{nome}",
                        "email" => "Enviar e-mail para %{nome}" }.freeze

      def lead = hash(@lead_context["lead"])
      def contact = hash(@lead_context["contato"])
      def company = hash(@lead_context["empresa"])
      def activities = list(@lead_context["atividades"])
      def messages = list(@context["mensagens"]).presence || list(@lead_context["mensagens"])
      def stage = lead["etapa"] || "sem etapa"
      def first_name = contact["nome"].to_s.split.first || "tudo bem"
      def who = [ contact["nome"], company["nome"] && "(#{company['nome']})" ].compact.join(" ").presence || "O lead"
      def last_inbound? = messages.first&.dig("direcao") == "recebida"

      def stale?
        last = activities.filter_map { |a| Time.zone.parse(a["data"].to_s) rescue nil }.max
        last.nil? || last < 7.days.ago
      end

      def count(items, one, many) = "#{items.size} #{items.size == 1 ? one : many}"
      def hash(value) = value.is_a?(Hash) ? value : {}
      def list(value) = value.is_a?(Array) ? value.grep(Hash) : []
    end
  end
end
