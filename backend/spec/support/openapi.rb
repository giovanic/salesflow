# Especificação OpenAPI gerada a partir dos request specs (ADR-015):
#   OPENAPI=1 bundle exec rspec spec/requests
# Grava doc/openapi.yaml, servido em GET /api/v1/openapi.yaml.
if ENV["OPENAPI"]
  require "rspec/openapi"

  RSpec::OpenAPI.path = Rails.root.join("doc/openapi.yaml").to_s
  RSpec::OpenAPI.title = "SalesFlow API"
  RSpec::OpenAPI.application_version = "v1"
  RSpec::OpenAPI.info = {
    description: "API REST da SPA do SalesFlow. Autenticação por cookie httpOnly `sf_session` (POST /auth/sign_in); " \
                 "a organização ativa é a da sessão. Erros: { error: { code, message, details } }."
  }
  RSpec::OpenAPI.servers = [ { url: "http://localhost:3100", description: "Desenvolvimento" } ]
  RSpec::OpenAPI.request_headers = %w[Idempotency-Key]
  RSpec::OpenAPI.security_schemes = { "cookieSession" => { type: "apiKey", in: "cookie", name: "sf_session" } }
  RSpec::OpenAPI.example_types = %i[request]
  # Um exemplo por resposta basta; o resumo vem da descrição do teste.
  RSpec::OpenAPI.enable_example = false
  # Com vários testes na mesma rota, a descrição e a ordem dos parâmetros dependem de qual roda por último:
  # na ordem aleatória o arquivo mudava a cada execução e o CI (git diff --exit-code) falhava por sorte.
  RSpec.configure { |config| config.order = :defined }
end
