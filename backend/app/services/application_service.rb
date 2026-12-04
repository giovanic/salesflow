# Base dos serviços de domínio: `Classe.call(...)` instancia e executa.
class ApplicationService
  def self.call(...) = new(...).call

  private

  def transaction(&) = ActiveRecord::Base.transaction(&)
end
