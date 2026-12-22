# The record-level counterpart to AuditPolicy, which authorises the actions.
# This exists so `policy_scope(AuditEvent)` has somewhere to resolve: reading
# the log is a read for every role, and the tenant fence is applied by
# TenantScoped underneath rather than restated here.
class AuditEventPolicy < ApplicationPolicy
  def index? = readable?
  def show? = readable?

  class Scope < ApplicationPolicy::Scope
    def resolve = scope.all
  end
end
