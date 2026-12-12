# Contexto da requisição (ou do job). Reiniciado automaticamente pelo Rails a cada requisição.
# `data_import`: importação em andamento (o histórico dos registros aponta para ela).
# `leads_count`: leads da organização, contados uma vez por requisição ou job (Plans::Limits).
class Current < ActiveSupport::CurrentAttributes
  attribute :session, :user, :organization, :membership, :request_id, :ip_address, :user_agent,
    :data_import, :leads_count
end
