module Crm
  # Registra uma ligação (spec §8): atividade `call` com o resultado e as anotações (conta nos indicadores
  # `activities` e `calls`), conclui a tarefa da ligação quando informada (a cadência segue) e, se o contato
  # pediu para não ligar, suprime o telefone (o que também para a cadência com `opted_out`).
  class LogCall < ApplicationService
    OUTCOMES = {
      "answered" => "Atendeu", "no_answer" => "Não atendeu", "voicemail" => "Caixa postal",
      "wrong_number" => "Número errado", "do_not_call" => "Pediu para não ligar"
    }.freeze

    def initialize(lead:, outcome:, notes: nil, task_id: nil)
      @lead = lead
      @outcome = outcome.to_s
      @notes = notes
      @task_id = task_id.presence
    end

    def call
      raise ApplicationError::BusinessRule, "Resultado da ligação desconhecido" unless OUTCOMES.key?(@outcome)

      task = @task_id && @lead.activities.open_tasks.find(@task_id)
      transaction do
        activity = Activity.create!(kind: "call", lead: @lead, user: Current.user, subject: subject,
          outcome: OUTCOMES.fetch(@outcome), body: @notes)
        do_not_call if @outcome == "do_not_call"
        SaveActivity.call(activity: task, attributes: { completed: true }) if task
        activity
      end
    end

    private

    def contact = @lead.contact
    def subject = "Ligação para #{contact&.name.presence || @lead.display_name}".truncate(160)

    def do_not_call
      if contact&.phone_e164
        Privacy::Suppress.call(channel: "phone", address: contact.phone_e164, reason: "unsubscribed", audit: true)
      else
        Cadences::Interrupt.for_lead(@lead, reason: "opted_out")
      end
    end
  end
end
