require "rails_helper"

# Teste crítico 8: jobs não executam com contexto de organização incorreto.
RSpec.describe TenantJob do
  # Job de exemplo: lê uma função por id dentro do tenant do job.
  let(:probe_class) do
    stub_const("ProbeJob", Class.new(TenantJob) do
      cattr_accessor :seen
      def perform(_organization_id, role_id)
        self.class.seen = { tenant: ActsAsTenant.current_tenant, current: Current.organization, role: Role.find(role_id) }
      end
    end)
  end

  let!(:org_a) { create_organization(name: "Org A") }
  let!(:org_b) { create_organization(name: "Org B") }

  it "executa com a organização do primeiro argumento como tenant" do
    role_a = role_in(org_a, "sdr")
    probe_class.perform_now(org_a.id, role_a.id)
    expect(probe_class.seen).to include(tenant: org_a, current: org_a, role: role_a)
  end

  it "não enxerga registro de outra organização" do
    expect { probe_class.perform_now(org_a.id, role_in(org_b, "sdr").id) }
      .to raise_error(ActiveRecord::RecordNotFound)
  end

  it "recusa enfileirar para organização diferente da ativa" do
    within_tenant(org_a) do
      expect { probe_class.perform_later(org_b.id, SecureRandom.uuid) }
        .to raise_error(TenantJob::OrganizationMismatch)
      expect { probe_class.perform_later(org_a.id, SecureRandom.uuid) }.not_to raise_error
    end
  end

  it "recusa enfileirar sem organization_id" do
    expect { probe_class.perform_later(nil, SecureRandom.uuid) }.to raise_error(ArgumentError)
  end

  it "descarta o job de organização suspensa" do
    org_a.update!(status: "suspended")
    probe_class.seen = nil
    probe_class.perform_now(org_a.id, role_in(org_a, "sdr").id)
    expect(probe_class.seen).to be_nil
  end

  it "não deixa o tenant vazar para depois do job" do
    probe_class.perform_now(org_a.id, role_in(org_a, "sdr").id)
    expect(ActsAsTenant.current_tenant).to be_nil
  end
end
