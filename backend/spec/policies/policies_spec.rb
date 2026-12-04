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

  {
    "owner" => { company: true, lead_all: true, assign: true, import: true, export: true, configure: true },
    "admin" => { company: true, lead_all: true, assign: true, import: true, export: true, configure: true },
    "sales_manager" => { company: true, lead_all: true, assign: true, import: true, export: true, configure: true },
    "sdr" => { company: true, lead_all: false, assign: false, import: false, export: false, configure: false },
    "account_executive" => { company: false, lead_all: false, assign: false, import: false, export: false, configure: false },
    "viewer" => { company: false, lead_all: true, assign: false, import: false, export: false, configure: false }
  }.each do |role, expected|
    it "aplica a matriz de permissões do CRM para #{role}" do
      context = context_for(role)
      expect(CompanyPolicy.new(context, Company).create?).to be(expected[:company])
      expect(context.can?("leads.read_all")).to be(expected[:lead_all])
      expect(context.can?("leads.assign")).to be(expected[:assign])
      within_tenant(org) do
        expect(DataImportPolicy.new(context, DataImport.new(kind: "leads")).create?).to be(expected[:import])
        expect(DataExportPolicy.new(context, DataExport.new(resource: "companies")).create?).to be(expected[:export])
      end
      expect(PipelineStagePolicy.new(context, PipelineStage).create?).to be(expected[:configure])
      expect(LeadPolicy.new(context, Lead).index?).to be(true)
    end
  end

  it "escopo de leads: só os próprios sem leads.read_all" do
    sdr = context_for("sdr")
    viewer = context_for("viewer")
    mine, others = within_tenant(org) { [ create(:lead, owner: sdr.user), create(:lead, owner: owner) ] }
    within_tenant(org) do
      expect(LeadPolicy::Scope.new(sdr, Lead.all).resolve).to contain_exactly(mine)
      expect(LeadPolicy::Scope.new(viewer, Lead.all).resolve).to contain_exactly(mine, others)
      expect(LeadPolicy.new(sdr, others).show?).to be(false)
      expect(LeadPolicy.new(viewer, others).update?).to be(false)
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
