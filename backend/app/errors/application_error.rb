# Erro de domínio com código estável para a API. Serviços levantam; ErrorHandling converte em JSON.
class ApplicationError < StandardError
  attr_reader :code, :status, :details

  def initialize(message = nil, code: nil, status: nil, details: nil)
    @code = code || self.class::CODE
    @status = status || self.class::STATUS
    @details = details
    super(message || self.class::MESSAGE)
  end

  CODE = "error".freeze
  STATUS = :unprocessable_content
  MESSAGE = "Não foi possível concluir a operação".freeze

  class Unauthenticated < ApplicationError
    CODE = "unauthenticated".freeze
    STATUS = :unauthorized
    MESSAGE = "Faça login para continuar".freeze
  end

  class OrganizationRequired < ApplicationError
    CODE = "organization_required".freeze
    STATUS = :forbidden
    MESSAGE = "Selecione uma organização para continuar".freeze
  end

  class Forbidden < ApplicationError
    CODE = "forbidden".freeze
    STATUS = :forbidden
    MESSAGE = "Você não tem permissão para esta ação".freeze
  end

  class Conflict < ApplicationError
    CODE = "conflict".freeze
    STATUS = :conflict
    MESSAGE = "Conflito com o estado atual do recurso".freeze
  end

  class InvalidToken < ApplicationError
    CODE = "invalid_token".freeze
    STATUS = :unprocessable_content
    MESSAGE = "Link inválido ou expirado".freeze
  end

  class BusinessRule < ApplicationError
    CODE = "business_rule_violation".freeze
    STATUS = :unprocessable_content
  end
end
