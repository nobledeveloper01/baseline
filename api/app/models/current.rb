# Request-scoped identity. Set once in ApplicationController after the bearer
# token is verified, and read by TenantScoped to fence every query.
class Current < ActiveSupport::CurrentAttributes
  attribute :user, :tenant, :request_id

  def tenant_id = tenant&.id

  def user=(user)
    super
    self.tenant = user&.tenant
  end
end
