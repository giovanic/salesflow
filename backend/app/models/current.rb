# Contexto da requisição (ou do job). Reiniciado automaticamente pelo Rails a cada requisição.
# `data_import`: importação em andamento (o histórico dos registros aponta para ela).
class Current < ActiveSupport::CurrentAttributes
  attribute :session, :user, :organization, :membership, :request_id, :ip_address, :user_agent,
    :data_import
end
