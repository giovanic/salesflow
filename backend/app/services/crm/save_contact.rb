module Crm
  class SaveContact < SaveRecord
    ATTRIBUTES = %i[name email phone job_title linkedin_url notes source legal_basis company_id].freeze

    private

    # Empresa de outra organização não é encontrada (escopo do tenant) → 404, como no resto da API.
    def before_save
      Company.find(@record.company_id) if @record.company_id.present? && @record.will_save_change_to_company_id?
    end
  end
end
