class AuditLogPolicy < ApplicationPolicy
  def index? = can?("audit_logs.read")
end
