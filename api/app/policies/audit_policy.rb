# Verifying the chain is a read, and auditors above all should be able to run
# it: the point of the feature is that the audited party cannot quietly edit
# the record, and an auditor who must ask permission to check that has not
# been given much.
class AuditPolicy < ApplicationPolicy
  def verify? = readable?
end
