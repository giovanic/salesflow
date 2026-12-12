require "rails_helper"

# O papel da aplicação só enxerga a organização ativa, mesmo em SQL escrito à mão, sem o escopo do acts_as_tenant.
RSpec.describe RowLevelSecurity do
  let(:connection) { ActiveRecord::Base.connection }
  let(:organization) { create_organization }
  let(:other) { create_organization }

  before do
    within_tenant(organization) { create(:company, name: "Da casa") }
    within_tenant(other) { create(:company, name: "De fora") }
  end

  # Papel da aplicação e código do app (sem o acesso livre dos exemplos); no fim, volta ao papel de antes.
  def as_application(&)
    previous = connection.select_value("SELECT current_setting('role')")
    connection.execute("SET ROLE #{described_class::ROLE}")
    AppCode.run(&)
  ensure
    connection.execute("SET ROLE #{previous}")
  end

  def names = connection.select_values("SELECT name FROM companies ORDER BY name")

  it "toda tabela com organization_id tem a política" do
    expect(described_class.protected_tables).to match_array(described_class.tenant_tables)
    expect(described_class.protected_tables).to include("companies", "contacts", "messages", "privacy_requests", "audit_logs")
  end

  it "SQL sem filtro só devolve a organização ativa" do
    as_application do
      within_tenant(organization) { expect(names).to eq([ "Da casa" ]) }
      within_tenant(other) { expect(names).to eq([ "De fora" ]) }
      expect(names).to be_empty
    end
  end

  it "não altera, não apaga e não grava linha de outra organização" do
    as_application do
      within_tenant(organization) do
        expect(connection.update("UPDATE companies SET name = 'x' WHERE organization_id = '#{other.id}'")).to eq(0)
        expect(connection.delete("DELETE FROM companies WHERE organization_id = '#{other.id}'")).to eq(0)
        expect do
          connection.transaction(requires_new: true) do
            connection.execute("INSERT INTO tags (organization_id, name, created_at, updated_at) VALUES ('#{other.id}', 'x', now(), now())")
          end
        end.to raise_error(ActiveRecord::StatementInvalid, /row-level security/)
        # A transação desfeita não deixa a conexão sem a organização.
        expect(names).to eq([ "Da casa" ])
      end
    end
  end

  it "volta à organização certa quando a transação em que ela mudou é desfeita" do
    as_application do
      within_tenant(organization) do
        names
        connection.transaction(requires_new: true) do
          within_tenant(other) { expect(names).to eq([ "De fora" ]) }
          raise ActiveRecord::Rollback
        end
        expect(names).to eq([ "Da casa" ])
      end
    end
  end

  it "without_tenant enxerga todas, de propósito" do
    as_application { ActsAsTenant.without_tenant { expect(names).to eq([ "Da casa", "De fora" ]) } }
  end

  it "registra a auditoria de ações sem organização" do
    as_application { expect(AuditLog.record!("user.sign_in_failed", organization: nil)).to be_persisted }
  end
end
