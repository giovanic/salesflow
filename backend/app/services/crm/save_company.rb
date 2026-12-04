module Crm
  class SaveCompany < SaveRecord
    ATTRIBUTES = %i[name legal_name document domain website phone segment size city state linkedin_url
      description source].freeze
  end
end
