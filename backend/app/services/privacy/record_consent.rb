module Privacy
  # Grava o consentimento do contato num canal (criando ou trocando) e registra no histórico do contato.
  class RecordConsent < ApplicationService
    def initialize(contact:, channel:, status:, source:)
      @contact = contact
      @channel = channel.to_s
      @status = status.to_s
      @source = source
    end

    def call
      transaction do
        consent = @contact.consents.find_or_initialize_by(channel: @channel)
        before = consent.persisted? ? consent.status : nil
        consent.assign_attributes(status: @status, source: @source, recorded_at: Time.current,
          recorded_by: Current.user)
        consent.save!
        if before != @status
          @contact.record_history!("consent_changed", { @channel => [ before, @status ] },
            metadata: { "source" => consent.source })
        end
        consent
      end
    end
  end
end
