# A supressão passa a guardar também o resumo HMAC do endereço (Privacy::AddressDigest). Na anonimização do
# titular o endereço em claro é apagado e o resumo continua bloqueando os envios.
class AddAddressDigestToSuppressions < ActiveRecord::Migration[8.1]
  REASONS = %w[unsubscribed bounced complained manual whatsapp_opt_out].freeze

  class MigrationSuppression < ActiveRecord::Base
    self.table_name = "suppressions"
  end

  def up
    add_column :suppressions, :address_digest, :string
    change_column_null :suppressions, :address, true
    add_index :suppressions, %i[organization_id channel address_digest], unique: true,
      name: "index_suppressions_on_org_channel_address_digest"
    add_check_constraint :suppressions, "address IS NOT NULL OR address_digest IS NOT NULL",
      name: "suppressions_address_or_digest_check"
    replace_reason_check(REASONS + %w[erasure])

    MigrationSuppression.reset_column_information
    MigrationSuppression.find_each do |row|
      digest = Privacy::AddressDigest.call(row.organization_id, row.channel, row.address)
      row.update_columns(address_digest: digest) if digest
    end
  end

  def down
    # Linhas anonimizadas (sem endereço) não podem voltar ao esquema antigo.
    execute "DELETE FROM suppressions WHERE address IS NULL"
    replace_reason_check(REASONS)
    remove_check_constraint :suppressions, name: "suppressions_address_or_digest_check"
    remove_index :suppressions, name: "index_suppressions_on_org_channel_address_digest"
    change_column_null :suppressions, :address, false
    remove_column :suppressions, :address_digest
  end

  private

  def replace_reason_check(reasons)
    remove_check_constraint :suppressions, name: "suppressions_reason_check"
    list = reasons.map { |r| "'#{r}'" }.join(", ")
    add_check_constraint :suppressions, "reason IN (#{list})", name: "suppressions_reason_check"
  end
end
