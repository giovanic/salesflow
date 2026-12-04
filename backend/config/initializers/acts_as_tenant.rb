# Toda consulta a um modelo com `acts_as_tenant :organization` exige organização definida.
# Esquecer de definir o contexto gera erro em vez de devolver dados de todas as organizações.
# Fluxos que legitimamente cruzam organizações (login, lista de organizações do usuário)
# usam `ActsAsTenant.without_tenant { ... }` de forma explícita.
ActsAsTenant.configure do |config|
  config.require_tenant = true
end
