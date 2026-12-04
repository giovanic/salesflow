# Importar exige `leads.import` e poder gravar tudo o que o tipo de importação cria.
class DataImportPolicy < ApplicationPolicy
  REQUIRED = {
    "companies" => %w[companies.manage],
    "contacts" => %w[contacts.manage companies.manage],
    "leads" => %w[leads.manage contacts.manage companies.manage]
  }.freeze

  def index? = can?("leads.import")
  def show? = same_organization? && index?
  def create? = index? && REQUIRED.fetch(record.kind, [ "none" ]).all? { |permission| can?(permission) }
  def update? = same_organization? && create?
  def start? = update?
end
