# Exportar exige `data.export` e ver o recurso; o arquivo só é baixado por quem pediu.
class DataExportPolicy < ApplicationPolicy
  READ = {
    "companies" => %w[companies.read],
    "contacts" => %w[contacts.read],
    "leads" => %w[leads.read leads.read_all]
  }.freeze

  def index? = can?("data.export")
  def create? = index? && READ.fetch(record.resource, []).any? { |permission| can?(permission) }
  def show? = same_organization? && index? && record.user_id == context.user&.id
  def download? = show?

  class Scope < ApplicationPolicy::Scope
    def resolve = super.where(user_id: context.user&.id)
  end
end
