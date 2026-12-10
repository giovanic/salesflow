module Ai
  module Features
    # Resumo do lead para o SDR que abre a ficha.
    class LeadSummary < Base
      class << self
        def build_context(context, lead, _params) = Context::LeadSnapshot.call(context, lead)

        def schema
          object("resumo" => text(600), "pontos" => texts(5, 200), "temperatura" => choice(%w[frio morno quente]),
            "lacunas" => texts(5, 200))
        end

        def instructions
          <<~TEXT
            Recurso: resumo do lead. Escreva para o SDR que acabou de abrir a ficha e precisa entender em segundos onde a prospecção está.
            - resumo: até 600 caracteres, com quem é, em que pé está e o que aconteceu de mais recente.
            - pontos: até 5 fatos úteis para a próxima conversa (até 200 caracteres cada).
            - temperatura: "quente" se o contato mostrou interesse recente, "morno" se há troca sem sinal claro, "frio" se não há resposta.
            - lacunas: até 5 coisas que ainda não se sabem e ajudariam a qualificar (orçamento, quem decide, prazo, necessidade).
          TEXT
        end
      end
    end
  end
end
