# Runs daily. Evidence silently ageing out is the most common way a compliance
# programme drifts: nothing changes in the product, the dates simply pass.
#
# The sweep crosses tenants deliberately, which is why it goes through
# `unscoped_across_tenants` and then re-establishes Current.tenant per tenant
# rather than reading everything at once. Writing audit events needs a tenant
# in scope, and each event must land against the right one.
class EvidenceExpirySweepJob < ApplicationJob
  queue_as :default

  WARN_WINDOW = 30.days

  def perform(as_of: Date.current)
    tenant_ids = Evidence.unscoped_across_tenants do
      Evidence.where("expires_on IS NOT NULL AND expires_on <= ?",
                     as_of + WARN_WINDOW).distinct.pluck(:tenant_id)
    end

    tenant_ids.each { |id| sweep_tenant(Tenant.find(id), as_of) }
  end

  private

  def sweep_tenant(tenant, as_of)
    Current.tenant = tenant
    expired = Evidence.where("expires_on < ?", as_of)
    expiring = Evidence.expiring_within(WARN_WINDOW.in_days.to_i)

    return if expired.empty? && expiring.empty?

    AuditEvent.record!(
      action: "evidence.expiry_sweep",
      subject: tenant,
      actor: nil,
      changeset: {
        as_of: as_of.to_s,
        expired: expired.map { |e| e.control_adoption.control.reference },
        expiring_soon: expiring.map { |e| e.control_adoption.control.reference }
      }
    )
  ensure
    Current.tenant = nil
  end
end
