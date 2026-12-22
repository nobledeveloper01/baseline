# Row-scoped multi-tenancy.
#
# Every tenant-owned model includes this. The default scope means a developer
# writing Risk.all cannot accidentally read across tenants: there is no code
# path to the table that is not already filtered. Crossing that line has to be
# deliberate and visible, which is what `unscoped_across_tenants` is for.
#
# The alternative, a Postgres schema per tenant, was rejected. It makes every
# migration O(tenants), and it rules out the cross-tenant aggregate queries
# this product exists to answer ("how many of our clients have implemented
# A.5.7 at all?").
module TenantScoped
  extend ActiveSupport::Concern

  class MissingTenantError < StandardError; end

  included do
    belongs_to :tenant

    default_scope do
      if Current.tenant_id
        where(tenant_id: Current.tenant_id)
      elsif Thread.current[:baseline_allow_cross_tenant]
        all
      else
        raise MissingTenantError,
          "#{name} was queried with no Current.tenant. Wrap deliberate " \
          "cross-tenant work in #{name}.unscoped_across_tenants."
      end
    end

    before_validation { self.tenant ||= Current.tenant }

    validate :tenant_must_match_current_request
  end

  class_methods do
    # Deliberate, visible escape hatch for reporting jobs and migrations.
    def unscoped_across_tenants
      previous = Thread.current[:baseline_allow_cross_tenant]
      Thread.current[:baseline_allow_cross_tenant] = true
      unscoped { yield }
    ensure
      Thread.current[:baseline_allow_cross_tenant] = previous
    end
  end

  private

  def tenant_must_match_current_request
    return if Current.tenant_id.nil?
    return if tenant_id == Current.tenant_id

    errors.add(:tenant_id, "does not belong to the current tenant")
  end
end
