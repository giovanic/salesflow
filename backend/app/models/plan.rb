# Catálogo de planos (PRD e ADR-034). Nomes e preços vêm do PRD; os limites são a primeira proposta. Fica no código:
# mudar um limite é decisão de produto, com revisão e histórico. nil = sem limite (ou preço sob consulta).
# Não há cobrança automática: quem troca o plano é o time do SalesFlow (`bin/rails plans:set`).
Plan = Data.define(:key, :label, :price, :members, :leads, :campaigns, :messages, :integrations, :ai_credits) do
  def self.all = Plan::CATALOG.values
  def self.fetch(key) = Plan::CATALOG.fetch(key)
  def self.keys = Plan::CATALOG.keys

  # Para comparar na tela: o piloto só aparece para quem está nele.
  def self.offered_to(plan) = all.reject { |item| item.key == "pilot" && plan.key != "pilot" }
end

# `price`: reais por mês. `campaigns`: em andamento. `messages` e `ai_credits`: por mês.
Plan::CATALOG = [
  Plan.new(key: "pilot", label: "Piloto", price: nil,
    members: 20, leads: 20_000, campaigns: 10, messages: 10_000, integrations: 10, ai_credits: 10_000),
  Plan.new(key: "starter", label: "Starter", price: 197,
    members: 3, leads: 2_000, campaigns: 3, messages: 2_000, integrations: 2, ai_credits: 500),
  Plan.new(key: "growth", label: "Growth", price: 397,
    members: 10, leads: 10_000, campaigns: 10, messages: 10_000, integrations: 5, ai_credits: 1_500),
  Plan.new(key: "business", label: "Business", price: 797,
    members: 30, leads: 50_000, campaigns: 30, messages: 40_000, integrations: 15, ai_credits: 4_000),
  Plan.new(key: "enterprise", label: "Enterprise", price: nil,
    members: nil, leads: nil, campaigns: nil, messages: nil, integrations: nil, ai_credits: nil)
].index_by(&:key).freeze
