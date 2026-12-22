# How one Annex A control relates to one management system clause.
#
#   satisfies  implementing this control is substantially how the clause is
#              met in practice (clause 7.2 competence, by A.6.3 training)
#   supports   the control contributes but does not on its own discharge it
#   evidences  the control produces the records the clause requires
#
# The distinction matters for the contradiction check: only a `satisfies`
# link justifies saying a clause cannot be established while the control
# behind it is not. A `supports` link is weaker and is reported as context
# rather than as a finding, because overstating it would produce exactly the
# confident-but-wrong output this project is arguing against.
class ClauseControlLink < ApplicationRecord
  RELATIONS = %w[satisfies supports evidences].freeze

  belongs_to :clause
  belongs_to :control

  validates :relation, inclusion: { in: RELATIONS }
  validates :control_id, uniqueness: { scope: :clause_id }

  scope :satisfying, -> { where(relation: "satisfies") }
end
