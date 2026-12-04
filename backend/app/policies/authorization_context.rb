# Quem está agindo: o usuário e, quando há organização ativa, sua participação nela.
# É o `pundit_user` de todas as policies.
AuthorizationContext = Data.define(:user, :membership) do
  def organization = membership&.organization
  def can?(permission) = membership.present? && membership.can?(permission)
  def platform_admin? = user&.platform_admin? || false
end
