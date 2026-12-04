require "rails_helper"

RSpec.describe Distribution::RoundRobin do
  let!(:org) { create_organization }
  let(:users) { Array.new(3) { create(:user) }.sort_by(&:id) }

  before { users.each { add_member(org, user: _1) } }

  def team_with(members)
    within_tenant(org) do
      create(:team).tap do |team|
        members.each { |user, receives = true| team.team_memberships.create!(user: user, receives_leads: receives) }
      end
    end
  end

  def next_owner(team) = within_tenant(org) { Lead.transaction { described_class.next_owner(team.reload) } }

  it "reparte em ordem e volta ao início" do
    team = team_with(users)
    picks = Array.new(7) { next_owner(team) }

    expect(picks).to eq([ users[0], users[1], users[2], users[0], users[1], users[2], users[0] ].map(&:id))
    expect(team.reload.last_assigned_user_id).to eq(users[0].id)
  end

  it "pula suspensos e quem não recebe leads" do
    team = team_with([ [ users[0], true ], [ users[1], false ], [ users[2], true ] ])
    within_tenant(org) { membership_of(users[2], org).update!(status: "suspended") }

    expect(Array.new(3) { next_owner(team) }).to eq([ users[0].id ] * 3)
  end

  it "devolve nil sem elegíveis" do
    team = team_with([ [ users[0], false ] ])
    expect(next_owner(team)).to be_nil
  end

  it "continua do ponteiro quando o último escolhido saiu da equipe" do
    team = team_with(users)
    next_owner(team) # users[0]
    next_owner(team) # users[1]
    within_tenant(org) { team.team_memberships.find_by!(user: users[1]).destroy! }

    expect(next_owner(team)).to eq(users[2].id)
  end

  context "sob concorrência" do
    self.use_transactional_tests = false

    after do
      ActsAsTenant.without_tenant do
        [ AuditLog, TeamMembership, Team ].each(&:delete_all)
        Organization.update_all(default_team_id: nil)
        [ Membership, Invitation, Role, PipelineStage, Organization, Session, User ].each(&:delete_all)
      end
    end

    it "não repete a pessoa" do
      team = team_with(users.first(2))
      barrier = Queue.new
      threads = Array.new(2) do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            barrier.pop
            within_tenant(org) { Lead.transaction { described_class.next_owner(Team.find(team.id)).tap { sleep 0.05 } } }
          end
        end
      end
      2.times { barrier << true }

      expect(threads.map(&:value)).to contain_exactly(users[0].id, users[1].id)
    end
  end
end
