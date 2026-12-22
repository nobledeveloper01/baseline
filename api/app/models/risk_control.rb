class RiskControl < ApplicationRecord
  CONTRIBUTIONS = %w[mitigating detective compensating].freeze

  belongs_to :risk
  belongs_to :control_adoption

  validates :contribution, inclusion: { in: CONTRIBUTIONS }
  validates :control_adoption_id, uniqueness: { scope: :risk_id }
  validate :same_tenant

  private

  # Both sides are tenant-scoped, so in normal operation this cannot fail.
  # It is here because the join table itself carries no tenant_id, which
  # means a crafted request supplying someone else's adoption id would
  # otherwise link across tenants.
  def same_tenant
    return if risk.nil? || control_adoption.nil?
    return if risk.tenant_id == control_adoption.tenant_id

    errors.add(:control_adoption, "belongs to a different tenant")
  end
end
