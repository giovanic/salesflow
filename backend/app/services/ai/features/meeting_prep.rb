module Ai
  module Features
    # Preparação de reunião para o executivo. Quem vê a reunião vê o lead dela (regra da Sprint 3), então o
    # contexto do lead é montado a partir da reunião, sem a checagem de LeadPolicy.
    class MeetingPrep < Base
      class << self
        def subject = :meeting

        def authorize!(context, meeting)
          super
          raise Pundit::NotAuthorizedError unless MeetingPolicy.new(context, meeting).show?
        end

        def build_context(context, meeting, _params)
          Context::LeadSnapshot.call(context, meeting.lead).merge(
            "reuniao" => { "quando" => meeting.scheduled_at.iso8601, "duracao_min" => meeting.duration_minutes,
                           "local" => Context::Scrub.text(meeting.location, 200), "notas" => Context::Scrub.text(meeting.notes, 1000),
                           "executivo" => meeting.assigned_to&.name, "agendada_por" => meeting.booked_by&.name }
          )
        end

        def schema
          object("contexto" => text(600), "dores" => texts(5, 200), "historico" => texts(8, 200),
            "perguntas" => texts(8, 200), "riscos" => texts(5, 200), "objetivo_sugerido" => text(300))
        end

        def instructions
          <<~TEXT
            Recurso: preparação de reunião. Prepare o executivo para a reunião em "reuniao" com este lead.
            - contexto: até 600 caracteres, quem é, como chegou até aqui e o que espera da reunião.
            - dores: até 5 dores ou necessidades citadas no histórico.
            - historico: até 8 marcos da prospecção, do mais antigo ao mais recente.
            - perguntas: até 8 perguntas para conduzir a reunião.
            - riscos: até 5 pontos de atenção (objeções, concorrência, falta de decisor).
            - objetivo_sugerido: até 300 caracteres, o que sair da reunião para ela ter dado certo.
            Itens até 200 caracteres cada.
          TEXT
        end
      end
    end
  end
end
