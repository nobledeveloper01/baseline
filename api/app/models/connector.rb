# A configured source of automated evidence.
#
# The point of this model is not integration breadth. It is that a source can
# be *silently dead* — a token expires, a permission is revoked, a webhook is
# removed — and every compliance dashboard in this category keeps showing the
# last good result. Here, a connector that has not succeeded within its
# expected interval invalidates the evidence it produced, so the coverage
# number falls instead of holding steady on data nobody is refreshing.
class Connector < ApplicationRecord
  include TenantScoped

  KINDS = %w[github_branch_protection github_org_security manual_upload].freeze

  has_many :collection_runs, dependent: :destroy
  has_many :evidences, dependent: :nullify

  validates :name, presence: true, uniqueness: { scope: :tenant_id }
  validates :kind, inclusion: { in: KINDS }
  validates :expected_interval_hours,
    numericality: { in: 1..8760 }

  scope :enabled, -> { where(enabled: true) }

  # The grace multiplier means a single missed cycle does not immediately
  # invalidate everything: a job that runs hourly and is twenty minutes late
  # is late, not broken. Two consecutive misses is a real signal.
  GRACE = 2

  def deadline
    return nil unless enabled?

    (last_success_at || created_at) + (expected_interval_hours * GRACE).hours
  end

  def healthy?(as_of: Time.current)
    return false unless enabled?
    return false if last_success_at.nil?

    deadline > as_of
  end

  def health(as_of: Time.current)
    return :disabled unless enabled?
    return :never_run if last_success_at.nil?

    healthy?(as_of:) ? :healthy : :stale
  end

  def hours_since_success(as_of: Time.current)
    return nil if last_success_at.nil?

    ((as_of - last_success_at) / 3600).round(1)
  end
end
