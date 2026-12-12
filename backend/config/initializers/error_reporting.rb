require Rails.root.join("lib/logging/error_subscriber")

# Para enviar também a um serviço externo (Sentry, por exemplo), inscreva-o aqui: o ponto de captura é este.
Rails.error.subscribe(Logging::ErrorSubscriber.new)
