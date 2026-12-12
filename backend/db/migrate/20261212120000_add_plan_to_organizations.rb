# Plano da organização (catálogo em app/models/plan.rb). Quem já existe entra no piloto.
class AddPlanToOrganizations < ActiveRecord::Migration[8.1]
  def change
    add_column :organizations, :plan, :string, null: false, default: "pilot"
    add_check_constraint :organizations, "plan IN ('pilot', 'starter', 'growth', 'business', 'enterprise')", name: "organizations_plan_check"
    # Mensagens do mês, contadas antes de cada passo de e-mail ou WhatsApp das cadências.
    add_index :messages, %i[organization_id created_at status], where: "direction = 'outbound'", name: "index_messages_outbound_by_month"
  end
end
