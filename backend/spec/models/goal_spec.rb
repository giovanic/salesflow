require "rails_helper"

RSpec.describe Goal do
  let!(:org) { create_organization }
  let(:sdr) { create(:user) }

  around { |example| within_tenant(org) { example.run } }

  before { add_member(org, user: sdr) }

  def goal(**attributes)
    Goal.new(metric: "meetings_held", period: "month", starts_on: Date.new(2026, 12, 1), target: 10, user: sdr,
      **attributes)
  end

  it "é válida com os dados mínimos" do
    expect(goal).to be_valid
  end

  it "semana começa na segunda e mês no dia 1" do
    expect(goal(period: "week", starts_on: Date.new(2026, 12, 2))).not_to be_valid
    expect(goal(period: "week", starts_on: Date.new(2026, 11, 30))).to be_valid
    expect(goal(starts_on: Date.new(2026, 12, 2))).not_to be_valid
  end

  it "tem exatamente um alvo: pessoa ou equipe" do
    team = create(:team)
    expect(goal(team: team)).not_to be_valid
    expect(goal(user: nil)).not_to be_valid
    expect(goal(user: nil, team: team)).to be_valid
  end

  it "indicador do catálogo e alvo positivo" do
    expect(goal(metric: "emails_sent")).not_to be_valid
    expect(goal(target: 0)).not_to be_valid
  end

  it "não repete meta do mesmo alvo, indicador e período" do
    goal.save!
    duplicate = goal(target: 20)
    expect(duplicate).not_to be_valid
    expect(goal(metric: "calls")).to be_valid
  end

  it "pessoa precisa ser membro ativo" do
    expect(goal(user: create(:user))).not_to be_valid
  end
end
