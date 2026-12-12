module Imports
  # Grava uma linha da planilha. Devolve :created, :updated ou :skipped (duplicado com a estratégia
  # "skip"); erros de validação sobem como exceção e a linha é contada como falha.
  #
  # Duplicidade: empresa por CNPJ → domínio → nome; contato por e-mail (ou nome na mesma empresa,
  # sem e-mail); lead por lead em andamento do mesmo contato (ou da empresa, sem contato).
  class RowImporter
    COMPANY_FIELDS = Fields::COMPANY.keys.freeze
    CONTACT_FIELDS = Fields::CONTACT.keys.freeze

    def initialize(import)
      @import = import
      @kind = import.kind
      @update = import.option(:duplicate_strategy) == "update"
      @source = import.option(:source).presence
      @option_tags = Array(import.option(:tags))
    end

    def call(values)
      case @kind
      when "companies" then import_company(values)
      when "contacts" then import_contact(values)
      else import_lead(values)
      end
    end

    private

    def import_company(values)
      _company, outcome = upsert_company(pick(values, COMPANY_FIELDS), tags: row_tags(values))
      raise ApplicationError::BusinessRule, "Informe o nome da empresa" if outcome == :missing

      outcome
    end

    def import_contact(values)
      company, = upsert_company(pick(values, COMPANY_FIELDS, prefix: "company_"))
      _contact, outcome = upsert_contact(pick(values, CONTACT_FIELDS), company, tags: row_tags(values))
      raise ApplicationError::BusinessRule, "Informe o nome do contato" if outcome == :missing

      outcome
    end

    def import_lead(values)
      company, = upsert_company(pick(values, COMPANY_FIELDS, prefix: "company_"))
      contact_attributes = pick(values, CONTACT_FIELDS, prefix: "contact_")
      contact, contact_outcome = upsert_contact(contact_attributes, company)
      if contact_outcome == :missing && contact_attributes.any?
        raise ApplicationError::BusinessRule, "Informe o nome do contato"
      end
      raise ApplicationError::BusinessRule, "Linha sem contato nem empresa" if contact.nil? && company.nil?

      existing = open_lead_for(contact, company)
      attributes = lead_attributes(values)
      return create_lead(contact, company, attributes, row_tags(values)) unless existing
      return :skipped unless @update

      existing.assign_attributes(attributes.compact_blank.except(:owner_id))
      save_existing(existing, row_tags(values))
    end

    def pick(values, fields, prefix: "")
      fields.to_h { |field| [ field.to_sym, values["#{prefix}#{field}"].presence ] }.compact
    end

    def row_tags(values)
      values["tags"].to_s.split(/[,;|]/).map(&:squish).compact_blank + @option_tags
    end

    # --- Empresa ---------------------------------------------------------------------------

    def upsert_company(attributes, tags: [])
      return [ nil, :missing ] if attributes.empty?

      attributes[:document] = normalize_document(attributes[:document])
      attributes[:size] = size_bucket(attributes[:size])
      existing = find_company(attributes)
      return [ existing, @update ? save_existing(existing.tap { _1.assign_attributes(attributes) }, tags) : :skipped ] if existing
      return [ nil, :missing ] if attributes[:name].blank?

      company = Crm::SaveCompany.call(record: Company.new,
        attributes: attributes.merge(source: @source, tags: tags.presence).compact)
      [ company, :created ]
    end

    def find_company(attributes)
      (attributes[:document] && Company.find_by(document: attributes[:document])) ||
        ((domain = CrmNormalization::DOMAIN.call(attributes[:domain] || attributes[:website])) &&
          Company.find_by(domain: domain)) ||
        (attributes[:name] && Company.where("lower(name) = ?", attributes[:name].squish.downcase).first)
    end

    # CNPJ salvo como número no Excel perde os zeros à esquerda.
    def normalize_document(document)
      digits = document.to_s.gsub(/\D/, "")
      return if digits.empty?

      digits.length.between?(12, 13) ? digits.rjust(14, "0") : digits
    end

    def size_bucket(size)
      return size unless size.to_s.match?(/\A\d+\z/)

      count = size.to_i
      Company::SIZES.find { |bucket| count <= (bucket.split("-").last.to_i.nonzero? || Float::INFINITY) }
    end

    # --- Contato ---------------------------------------------------------------------------

    def upsert_contact(attributes, company, tags: [])
      return [ nil, :missing ] if attributes[:name].blank? && attributes[:email].blank?

      existing = find_contact(attributes, company)
      if existing
        return [ existing, :skipped ] unless @update

        existing.assign_attributes(attributes)
        existing.company ||= company
        return [ existing, save_existing(existing, tags) ]
      end
      return [ nil, :missing ] if attributes[:name].blank?

      contact = Crm::SaveContact.call(record: Contact.new, attributes: attributes.merge(
        company_id: company&.id, source: @source, legal_basis: @import.option(:legal_basis), tags: tags.presence
      ).compact)
      [ contact, :created ]
    end

    def find_contact(attributes, company)
      return Contact.find_by(email: attributes[:email].strip.downcase) if attributes[:email]
      return unless company

      Contact.where(company: company).where("lower(name) = ?", attributes[:name].squish.downcase).first
    end

    # --- Lead ------------------------------------------------------------------------------

    def open_lead_for(contact, company)
      leads = Lead.with_status("open")
      contact ? leads.find_by(contact: contact) : leads.find_by(company: company, contact_id: nil)
    end

    def lead_attributes(values)
      {
        estimated_value: parse_money(values["estimated_value"]),
        notes: values["lead_notes"].presence,
        owner_id: owner_for(values["owner_email"])
      }
    end

    def create_lead(contact, company, attributes, tags)
      attributes = attributes.merge(auto_assigned_owner) if attributes[:owner_id].nil? && @import.option(:auto_assign)
      Plans::Limits.current.check_lead!
      lead = Lead.new(contact: contact, company: company, pipeline_stage: entry_stage, source: @source,
        created_by: Current.user, **attributes)
      lead.save!
      lead.replace_tags!(tags, track: false) if tags.any?
      :created
    end

    # Linha sem responsável numa importação com distribuição automática: rodízio da equipe padrão
    # (na transação da linha; na pré-visualização o ponteiro volta junto com o resto).
    def auto_assigned_owner
      organization = @import.organization
      return {} unless organization.auto_assign_available?

      owner_id = Distribution::RoundRobin.next_owner(organization.default_team)
      owner_id ? { owner_id: owner_id, assignment_via: "auto_assign" } : {}
    end

    def entry_stage
      @entry_stage ||= (id = @import.option(:pipeline_stage_id)) ? PipelineStage.find(id) : PipelineStage.entry
    end

    def owner_for(email)
      return @import.option(:owner_id).presence if email.blank?

      @owners ||= Membership.active.joins(:user).pluck("users.email", :user_id).to_h
      @owners[email.strip.downcase] ||
        raise(ApplicationError::BusinessRule, "Responsável #{email} não é membro ativo da organização")
    end

    # "R$ 1.234,56" → 1234.56; "1234.56" → 1234.56
    def parse_money(value)
      return if value.blank?

      text = value.to_s.gsub(/[^\d,.-]/, "")
      text = text.delete(".").tr(",", ".") if text.include?(",")
      BigDecimal(text)
    rescue ArgumentError
      raise ApplicationError::BusinessRule, "Valor estimado inválido: #{value}"
    end

    # --- Comum -----------------------------------------------------------------------------

    def save_existing(record, tags)
      changed = record.changed?
      record.save!
      if tags.any?
        merged = (record.tags.map(&:name) + tags).uniq(&:downcase)
        changed ||= merged.size != record.tags.size
        record.replace_tags!(merged)
      end
      changed ? :updated : :skipped
    end
  end
end
