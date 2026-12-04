require "rails_helper"

RSpec.describe "Membros", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:owner_membership) { membership_of(owner, org) }

  before { sign_in_to(org, owner) }

  it "lista com paginação" do
    3.times { add_member(org) }
    get "/api/v1/memberships", params: { per_page: 2, page: 2 }
    expect(data.size).to eq(2)
    expect(json.dig("meta", "pagination")).to include("page" => 2, "per_page" => 2, "total" => 4, "total_pages" => 2)
  end

  it "altera função e status, com auditoria" do
    member = add_member(org, role: "sdr")
    patch "/api/v1/memberships/#{member.id}", params: { role_id: role_in(org, "sales_manager").id, status: "suspended" }, as: :json

    expect(response).to have_http_status(:ok)
    expect(data).to include("status" => "suspended")
    expect(data.dig("role", "key")).to eq("sales_manager")
    log = AuditLog.find_by!(action: "membership.updated", auditable_id: member.id)
    expect(log.actor).to eq(owner)
    expect(log.changeset.keys).to contain_exactly("role_id", "status")
  end

  it "não deixa alterar a própria participação" do
    patch "/api/v1/memberships/#{owner_membership.id}", params: { role_id: role_in(org, "viewer").id }, as: :json
    expect(response).to have_http_status(:forbidden)
  end

  it "proprietário rebaixa outro proprietário" do
    second_owner = add_member(org, role: "owner")
    patch "/api/v1/memberships/#{second_owner.id}", params: { role_id: role_in(org, "admin").id }, as: :json
    expect(response).to have_http_status(:ok)
    expect(data.dig("role", "key")).to eq("admin")
  end

  it "remove membro" do
    member = add_member(org)
    delete "/api/v1/memberships/#{member.id}"
    expect(response).to have_http_status(:no_content)
    expect(within_tenant(org) { Membership.exists?(member.id) }).to be(false)
  end
end
