module Privacy
  # Contatos que podem ser o titular, pelo e-mail ou telefone informado: no cadastro do contato ou nas mensagens
  # trocadas com ele (endereço antigo). O encarregado confere e marca quais são mesmo a pessoa.
  class LocateSubject < ApplicationService
    LIMIT = 50

    def initialize(email:, phone:)
      @email = Suppression.normalize_address("email", email)
      @phones = Phone.variants(Phone.e164(phone))
    end

    def call
      matches = Hash.new { |hash, id| hash[id] = [] }
      available = Contact.identified
      available.where(email: @email).ids.each { |id| matches[id] << "email" } if @email
      available.where(phone_e164: @phones).ids.each { |id| matches[id] << "phone" } if @phones.any?
      ids_by_message.each { |id| matches[id] << "message" if matches[id].empty? }

      contacts = available.where(id: matches.keys).includes(:company).order(:name, :id).limit(LIMIT).to_a
      counts = counts_for(contacts.map(&:id))
      contacts.map do |contact|
        { contact: contact, matched_by: matches[contact.id] }.merge(counts.transform_values { |by_id| by_id.fetch(contact.id, 0) })
      end
    end

    private

    def ids_by_message
      [ message_ids_for_email, message_ids_for_phones ].compact.flat_map { |scope| scope.distinct.pluck(:contact_id) }.uniq
    end

    # O remetente chega como "ana@x.com" ou "Ana <ana@x.com>".
    def message_ids_for_email
      return if @email.nil?

      wrapped = "%<#{Message.sanitize_sql_like(@email)}>%"
      Message.where(channel: "email")
        .where("LOWER(to_address) = :email OR LOWER(from_address) = :email OR to_address ILIKE :wrapped OR from_address ILIKE :wrapped",
          email: @email, wrapped: wrapped)
    end

    # A Meta manda o número sem o "+".
    def message_ids_for_phones
      return if @phones.empty?

      forms = @phones + @phones.map { |phone| phone.delete_prefix("+") }
      Message.where(channel: "whatsapp").where("to_address IN (:forms) OR from_address IN (:forms)", forms: forms)
    end

    def counts_for(ids)
      leads = Lead.where(contact_id: ids)
      {
        leads_count: leads.group(:contact_id).count,
        conversations_count: Conversation.where(contact_id: ids).group(:contact_id).count,
        meetings_count: Meeting.joins(:lead).where(leads: { contact_id: ids }).group("leads.contact_id").count,
        activities_count: Activity.where(contact_id: ids).group(:contact_id).count
      }
    end
  end
end
