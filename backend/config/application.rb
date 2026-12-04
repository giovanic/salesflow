require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_view/railtie"

Bundler.require(*Rails.groups)

module SalesFlow
  class Application < Rails::Application
    config.load_defaults 8.1
    config.autoload_lib(ignore: %w[assets tasks logging])

    config.api_only = true
    config.time_zone = "Brasilia"
    config.i18n.available_locales = [ :"pt-BR", :en ]
    config.i18n.default_locale = :"pt-BR"

    # UUID como chave primária em todas as tabelas novas.
    config.generators do |g|
      g.orm :active_record, primary_key_type: :uuid
      g.test_framework :rspec
    end

    # A SPA autentica por cookie httpOnly assinado; API-only não traz o middleware de cookies.
    config.middleware.use ActionDispatch::Cookies

    config.active_job.queue_adapter = :sidekiq

    # Credenciais nunca ficam no repositório: tudo por variável de ambiente.
    config.active_record.encryption.primary_key = ENV["AR_ENCRYPTION_PRIMARY_KEY"]
    config.active_record.encryption.deterministic_key = ENV["AR_ENCRYPTION_DETERMINISTIC_KEY"]
    config.active_record.encryption.key_derivation_salt = ENV["AR_ENCRYPTION_KEY_DERIVATION_SALT"]

    config.x.app_url = ENV.fetch("APP_URL", "http://localhost:5173")
    config.x.mail_from = ENV.fetch("MAIL_FROM", "SalesFlow <nao-responda@salesflow.local>")
  end
end
