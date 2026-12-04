require "rails_helper"

RSpec.describe "Policies" do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let!(:other_org) { create_organization }

  def context_for(role)
    membership = role == "owner" ? membership_of(owner, org) : add_member(org, role: role)
    AuthorizationContext.new(user: membership.user, membership: membership)
  end

  {
    "owner" => { invite: true, manage_roles: true, audit: true, edit_org: true },
    "admin" => { invite: true, manage_roles: true, audit: true, edit_org: true },
    "sales_manager" => { invite: false, manage_roles: false, audit: false, edit_org: false },
    "sdr" => { invite: false, manage_roles: false, audit: false, edit_org: false },
    "account_executive" => { invite: false, manage_roles: false, audit: false, edit_org: false },
    "viewer" => { invite: false, manage_roles: false, audit: false, edit_org: false }
  }.each do |role, expected|
    it "aplica a matriz de permissões para #{role}" do
      context = context_for(role)
      expect(InvitationPolicy.new(context, Invitation).create?).to be(expected[:invite])
      expect(RolePolicy.new(context, Role).create?).to be(expected[:manage_roles])
      expect(AuditLogPolicy.new(context, AuditLog).index?).to be(expected[:audit])
      expect(OrganizationPolicy.new(context, org).update?).to be(expected[:edit_org])
      expect(MembershipPolicy.new(context, Membership).index?).to be(true)
    end
  end

  it "nega registros de outra organização mesmo com permissão" do
    context = context_for("owner")
    expect(RolePolicy.new(context, role_in(other_org, "sdr")).update?).to be(false)
    expect(OrganizationPolicy.new(context, other_org).update?).to be(false)
  end

  it "nega tudo sem organização ativa" do
    context = AuthorizationContext.new(user: owner, membership: nil)
    expect(MembershipPolicy.new(context, Membership).index?).to be(false)
    expect(OrganizationPolicy.new(context, Organization).create?).to be(true)
    expect(ApplicationPolicy::Scope.new(context, AuditLog.all).resolve).to be_empty
  end

  it "membro suspenso não tem permissão" do
    membership = add_member(org, role: "admin", status: "suspended")
    context = AuthorizationContext.new(user: membership.user, membership: membership)
    expect(InvitationPolicy.new(context, Invitation).create?).to be(false)
  end
end
