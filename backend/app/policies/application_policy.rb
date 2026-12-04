# Política padrão: nega tudo. Cada recurso libera explicitamente por permissão.
class ApplicationPolicy
  attr_reader :context, :record

  def initialize(context, record)
    @context = context
    @record = record
  end

  def index? = false
  def show? = false
  def create? = false
  def update? = false
  def destroy? = false

  private

  def can?(permission) = context.can?(permission)

  # Defesa em profundidade: além do escopo do acts_as_tenant, o registro precisa ser da organização ativa.
  def same_organization?
    context.organization.present? && record.respond_to?(:organization_id) &&
      record.organization_id == context.organization.id
  end

  class Scope
    attr_reader :context, :scope

    def initialize(context, scope)
      @context = context
      @scope = scope
    end

    def resolve
      return scope.none unless context.organization

      scope.where(organization_id: context.organization.id)
    end
  end
end
