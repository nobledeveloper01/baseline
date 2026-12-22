# Runs hourly. Finds connectors that have gone quiet and says so.
#
# Nothing here changes any evidence record: staleness is derived from the
# connector's last success, so it is already true the moment the deadline
# passes, whether or not this job has run. The job exists to write the audit
# event and to give somebody a reason to look, not to make the state correct.
class ConnectorHealthJob < ApplicationJob
  queue_as :default

  def perform(as_of: Time.current)
    tenant_ids = Connector.unscoped_across_tenants do
      Connector.where(enabled: true).distinct.pluck(:tenant_id)
    end

    tenant_ids.each { |id| check(Tenant.find(id), as_of) }
  end

  private

  def check(tenant, as_of)
    Current.tenant = tenant
    stale = Connector.enabled.reject { |c| c.healthy?(as_of:) }
    return if stale.empty?

    affected = Evidence.automated
                       .where(connector_id: stale.map(&:id))
                       .includes(control_adoption: :control)

    AuditEvent.record!(
      action: "connector.stale_detected", subject: tenant, actor: nil,
      changeset: {
        as_of: as_of.iso8601,
        connectors: stale.map do |c|
          { name: c.name, state: c.health(as_of:).to_s,
            hours_since_success: c.hours_since_success(as_of:),
            last_error: c.last_error }
        end,
        # The consequence, stated in the record itself. An alert that says a
        # connector is down is noise; one that says which controls just
        # stopped being provable is a task.
        controls_now_unverifiable:
          affected.map { |e| e.control_adoption.control.reference }.uniq
      }
    )
  ensure
    Current.tenant = nil
  end
end
