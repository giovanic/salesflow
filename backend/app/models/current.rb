# Contexto da requisição (ou do job). Reiniciado automaticamente pelo Rails a cada requisição.
class Current < ActiveSupport::CurrentAttributes
  attribute :session, :user, :organization, :membership, :request_id, :ip_address, :user_agent
end
