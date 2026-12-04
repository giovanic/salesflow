# Em desenvolvimento a SPA chama a API pelo proxy do Vite (mesma origem) e CORS não entra em jogo.
# Em ambientes com domínios diferentes, liste as origens permitidas em CORS_ORIGINS (separadas por vírgula).
origins = ENV.fetch("CORS_ORIGINS", "").split(",").map(&:strip).reject(&:empty?)

if origins.any?
  Rails.application.config.middleware.insert_before 0, Rack::Cors do
    allow do
      origins(*origins)
      resource "/api/*",
        headers: :any,
        methods: %i[get post put patch delete options head],
        credentials: true,
        expose: %w[X-Request-Id]
    end
  end
end
