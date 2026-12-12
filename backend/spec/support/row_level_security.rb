# `DATABASE_ROLE=salesflow_app bundle exec rspec` roda a suíte como o papel da aplicação, sujeito ao RLS.
# O código do app (requisição, job ou qualquer coisa com organização ativa) fica sob a regra de verdade; o exemplo em si,
# que prepara e confere dados sem organização ativa, enxerga todas.
module AppCode
  KEY = :running_app_code

  module_function

  def running? = Thread.current[KEY]

  def run
    previous = Thread.current[KEY]
    Thread.current[KEY] = true
    yield
  ensure
    Thread.current[KEY] = previous
  end
end

module AppCodeInRequests
  def call(env) = AppCode.run { super }
end

module FreeAccessInExamples
  private

  def desired_tenant_context
    ActsAsTenant.current_tenant || AppCode.running? ? super : [ "", "on" ]
  end
end

Rails.application.class.prepend(AppCodeInRequests)
ApplicationJob.around_perform { |_job, block| AppCode.run(&block) }
ActiveSupport.on_load(:active_record_postgresqladapter) { prepend FreeAccessInExamples }
