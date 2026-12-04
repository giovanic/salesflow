module Crm
  # Cria ou altera um lead. Aceita contato/empresa existentes (`contact_id`, `company_id`) ou novos
  # (`contact: {...}`, `company: {...}`), criados na mesma transação.
  #
  # Responsável: lead novo sem responsável fica com quem criou. Definir outra pessoa, ou trocar o
  # responsável depois, exige `leads.assign`.
  class SaveLead < SaveRecord
    ATTRIBUTES = %i[contact_id company_id pipeline_stage_id source estimated_value lost_reason notes].freeze

    def initialize(actor:, lead:, attributes:)
      super(record: lead, attributes: attributes)
      @actor = actor
    end

    private

    def before_save
      assign_owner
      resolve_references
      @record.company = create_company(@attributes[:company]) if @attributes[:company].present?
      @record.contact = create_contact(@attributes[:contact]) if @attributes[:contact].present?
    end

    def assign_owner
      requested = @attributes.key?(:owner_id) ? @attributes[:owner_id].presence : nil
      if @record.new_record?
        owner_id = @attributes.key?(:owner_id) ? requested : @actor.user_id
        ensure_can_assign! unless owner_id == @actor.user_id
        @record.owner_id = owner_id
      elsif @attributes.key?(:owner_id) && requested != @record.owner_id
        ensure_can_assign!
        @record.owner_id = requested
      end
    end

    def ensure_can_assign!
      return if @actor.can?("leads.assign")

      raise ApplicationError::Forbidden.new("Você não tem permissão para definir o responsável do lead",
        details: { missing_permissions: [ "leads.assign" ] })
    end

    # Ids de outra organização não aparecem no escopo do tenant → 404.
    def resolve_references
      Contact.find(@record.contact_id) if @record.contact_id.present? && @record.will_save_change_to_contact_id?
      Company.find(@record.company_id) if @record.company_id.present? && @record.will_save_change_to_company_id?
      return unless @record.pipeline_stage_id.present? && @record.will_save_change_to_pipeline_stage_id?

      PipelineStage.find(@record.pipeline_stage_id)
    end

    def create_company(attributes)
      ensure_permission!("companies.manage")
      SaveCompany.call(record: Company.new, attributes: attributes)
    end

    def create_contact(attributes)
      ensure_permission!("contacts.manage")
      attributes = attributes.to_h.symbolize_keys
      attributes[:company_id] ||= @record.company_id
      SaveContact.call(record: Contact.new, attributes: attributes)
    end

    def ensure_permission!(permission)
      return if @actor.can?(permission)

      raise ApplicationError::Forbidden.new(details: { missing_permissions: [ permission ] })
    end
  end
end
