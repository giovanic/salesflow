# Especificação OpenAPI gerada a partir dos request specs (ADR-015):
#   OPENAPI=1 bundle exec rspec spec/requests
# Sem TEST_ENV_NUMBER: com ela a gem trata a execução como parcial (parallel_tests), não remove o que
# sumiu nem reordena, e o arquivo sai diferente do gerado no CI.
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
  # Os testes rodam em ordem aleatória e a gem guarda os parâmetros e a descrição de cada resposta na ordem
  # em que vê os exemplos. Para o arquivo sair igual em qualquer execução (o CI compara com o commitado):
  # parâmetros por posição e nome; a descrição da resposta é a primeira, em ordem alfabética, dos exemplos.
  RSpec::OpenAPI.post_process_hook = lambda do |_path, records, spec|
    spec[:paths]&.each_value do |operations|
      operations.each_value do |operation|
        next unless operation.is_a?(Hash) && operation[:parameters].is_a?(Array)

        operation[:parameters].sort_by! { |parameter| [ parameter[:in].to_s, parameter[:name].to_s ] }
      end
    end
    records.group_by { |record| [ record.path.gsub(%r{/:([^:/]+)}, '/{\\1}'), record.http_method.downcase, record.status.to_s ] }
      .each do |(path, method, status), examples|
        response = spec.dig(:paths, path.to_sym, method.to_sym, :responses, status.to_sym)
        response[:description] = examples.map { |record| record.description.to_s }.min if response.is_a?(Hash)
      end
  end
end
