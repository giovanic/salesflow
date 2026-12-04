# ADR-005: permissão nova não chega sozinha às funções padrão existentes (só ao proprietário).
class AddCrmConfigurePermission < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE roles SET permissions = array_append(permissions, 'crm.configure'), updated_at = NOW()
      WHERE system AND key IN ('admin', 'sales_manager') AND NOT ('crm.configure' = ANY(permissions))
    SQL
  end

  def down
    execute "UPDATE roles SET permissions = array_remove(permissions, 'crm.configure') WHERE system"
  end
end
