class ApplicationJob < ActiveJob::Base
  # Falhas transitórias de banco: nova tentativa com espera crescente.
  retry_on ActiveRecord::Deadlocked, ActiveRecord::LockWaitTimeout, wait: :polynomially_longer, attempts: 5
  # Registro sumiu antes do job rodar: nada a fazer.
  discard_on ActiveJob::DeserializationError
end
