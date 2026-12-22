class ControlMapping < ApplicationRecord
  RELATIONS = %w[equivalent partial superset subset].freeze

  belongs_to :source_control, class_name: "Control"
  belongs_to :target_control, class_name: "Control"

  validates :relation, inclusion: { in: RELATIONS }
  validate :must_cross_frameworks

  private

  # A mapping between two controls in the same framework is almost always a
  # data-entry mistake: within one framework the relationship is hierarchy,
  # which the control codes already express.
  def must_cross_frameworks
    return if source_control.nil? || target_control.nil?
    return if source_control.framework_id != target_control.framework_id

    errors.add(:target_control, "must belong to a different framework")
  end
end
