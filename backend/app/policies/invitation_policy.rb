class InvitationPolicy < ApplicationPolicy
  def index? = can?("members.read")
  def create? = can?("members.manage")
  def resend? = same_organization? && can?("members.manage")
  def destroy? = resend?
end
