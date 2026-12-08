module Cadences
  # Como os passos ficam para um lead: dia (contando as esperas), assunto e corpo com as variáveis
  # preenchidas. O remetente é o dono do lead (ou quem pede).
  class Preview < ApplicationService
    def initialize(cadence:, lead:, sender:)
      @cadence = cadence
      @lead = lead
      @sender = sender
    end

    def call
      elapsed = 0
      last_subject = nil
      @cadence.steps.map do |step|
        elapsed += step.wait_minutes
        subject = subject_for(step, last_subject)
        last_subject = subject if step.kind == "email"
        {
          position: step.position, kind: step.kind, day: (elapsed / 1440) + 1, subject: subject,
          body: render(step.body), template_name: step.template_name,
          template_params: Array(step.template_params).map { |param| render(param) }
        }
      end
    end

    def self.reply_subject(subject) = subject.to_s.start_with?("Re:") ? subject : "Re: #{subject}"

    private

    def subject_for(step, last_subject)
      return render(step.subject) unless step.kind == "email" && step.reply_in_thread

      self.class.reply_subject(last_subject)
    end

    def render(text) = text && Template.render(text, contact: @lead.contact, sender: @sender)
  end
end
