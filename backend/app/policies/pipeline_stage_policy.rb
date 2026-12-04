class PipelineStagePolicy < ApplicationPolicy
  def index? = can?("leads.read") || can?("leads.read_all")
  def create? = can?("crm.configure")
  def update? = same_organization? && create?
  def destroy? = update?
  def reorder? = create?
end
