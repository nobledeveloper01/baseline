# One tenant's position on one control: whether they have implemented it, who
# owns it, and when it was last reviewed.
class ControlAdoption < ApplicationRecord
  include TenantScoped

  STATUSES = %w[not_implemented partial implemented not_applicable].freeze

  belongs_to :control
  belongs_to :owner, class_name: "User", optional: true
  has_many :evidences, dependent: :destroy
  has_many :risk_controls, dependent: :destroy
  has_many :risks, through: :risk_controls

  validates :status, inclusion: { in: STATUSES }
  validates :control_id, uniqueness: { scope: :tenant_id }
  validates :review_interval_days,
    numericality: { greater_than: 0, less_than_or_equal_to: 1825 }

  scope :implemented, -> { where(status: "implemented") }
  scope :in_scope, -> { where.not(status: "not_applicable") }

  def review_due_on
    return nil if last_reviewed_on.nil?

    last_reviewed_on + review_interval_days.days
  end

  def review_overdue? = review_due_on.present? && review_due_on < Date.current

  # Evidence that has not expired as at the given date. A control can be
  # marked implemented and still be unevidenced, which is exactly the gap an
  # auditor looks for, so this is deliberately not folded into `status`.
  def live_evidence(as_of: Date.current)
    evidences.where("expires_on IS NULL OR expires_on >= ?", as_of)
  end

  def evidenced?(as_of: Date.current) = live_evidence(as_of:).exists?

  # Evidence that is both unexpired and whose source is still reporting.
  # Loaded in Ruby rather than SQL because connector health is a function of
  # elapsed time against a per-connector interval, and pushing that into the
  # query would bury the rule in a CASE expression nobody reads.
  def verifiable_evidence(as_of: Time.current)
    evidences.select { |e| e.verifiable?(as_of:) }
  end

  def verifiable?(as_of: Time.current) = verifiable_evidence(as_of:).any?

  # Implemented, evidenced, and relying on a source that has gone quiet.
  # This is the state the dashboard must not render as green.
  def unverifiable?(as_of: Time.current)
    status == "implemented" && evidenced? && !verifiable?(as_of:)
  end
end
