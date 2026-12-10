require "rails_helper"

RSpec.describe Ai::Limits do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }

  before { add_member(org, user: sdr, role: "sdr") }

  def reserve(micros, user: sdr)
    within_tenant(org) { described_class.reserve!(organization: org, user: user, micros: micros) }
  end

  it "conta o gasto do mês e as reservas abertas contra o limite mensal" do
    enable_ai(org, monthly_credit_limit: 10) # 10 créditos = 100.000 micros
    within_tenant(org) do
      create(:ai_request, user: sdr, cost_micros: 60_000)
      create(:ai_request, user: sdr, status: "running", reserved_micros: 30_000)
    end

    expect { reserve(10_000) }.not_to raise_error
    expect { reserve(10_001) }.to raise_error(ApplicationError::BusinessRule) do |error|
      expect(error.code).to eq("ai_limit_reached")
      expect(error.details).to include(limit: "monthly")
    end
  end

  it "ignora o mês anterior" do
    enable_ai(org, monthly_credit_limit: 1)
    within_tenant(org) { create(:ai_request, user: sdr, cost_micros: 500_000, created_at: 40.days.ago) }
    expect { reserve(10_000) }.not_to raise_error
  end

  it "limita os pedidos de hoje da pessoa, sem contar os reaproveitados" do
    enable_ai(org, user_daily_limit: 2)
    within_tenant(org) do
      first = create(:ai_request, user: sdr)
      create(:ai_request, user: sdr, reused_from: first)
    end
    expect { reserve(0) }.not_to raise_error

    within_tenant(org) { create(:ai_request, user: sdr) }
    expect { reserve(0) }.to raise_error(ApplicationError::BusinessRule) { |e| expect(e.details).to include(limit: "daily") }
  end

  context "com dois pedidos ao mesmo tempo" do
    self.use_transactional_tests = false

    after do
      # Sem transação de teste: apaga a organização (as tabelas dela saem em cascata no banco) e as pessoas dela.
      ActsAsTenant.without_tenant do
        user_ids = Membership.where(organization_id: org.id).pluck(:user_id)
        Organization.where(id: org.id).delete_all
        User.where(id: user_ids).delete_all
      end
    end

    it "só um passa quando o saldo dá para um" do
      enable_ai(org, monthly_credit_limit: 1) # 10.000 micros
      outcomes = Queue.new
      threads = 2.times.map do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            within_tenant(org) do
              org.transaction do
                described_class.reserve!(organization: Organization.find(org.id), user: sdr, micros: 8_000)
                create(:ai_request, user: sdr, status: "pending", reserved_micros: 8_000)
                sleep 0.2
              end
            end
            outcomes << :ok
          rescue ApplicationError::BusinessRule
            outcomes << :limit
          end
        end
      end
      threads.each(&:join)

      results = 2.times.map { outcomes.pop }
      expect(results).to contain_exactly(:ok, :limit)
    end
  end
end
