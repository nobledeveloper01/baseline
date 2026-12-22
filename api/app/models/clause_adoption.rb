# A tenant's position on one clause of the management system.
#
# Separate from ControlAdoption because the questions differ. A control is
# implemented or not. A clause is a process: it is established when it exists
# and runs, and verified once an internal audit has confirmed it works. Those
# are different claims, and conflating them is how organisations arrive at
# certification believing clause 9.2 is done because somebody wrote a plan.
class ClauseAdoption < ApplicationRecord
  include TenantScoped

  STATUSES = %w[not_started in_progress established verified].freeze

  belongs_to :clause
  belongs_to :owner, class_name: "User", optional: true

  validates :status, inclusion: { in: STATUSES }
  validates :clause_id, uniqueness: { scope: :tenant_id }

  scope :incomplete, -> { where(status: %w[not_started in_progress]) }

  def reference = clause.reference
end
