# One requirement of the ISO/IEC 27001 management system, clauses 4 to 10.
#
# Shared across tenants, like Control: every organisation is assessed against
# the same clause 6.1.2, so the text is not duplicated per tenant. A tenant's
# position on a clause lives in ClauseAdoption.
#
# Clauses 1 to 3 are scope, normative references and terms. They carry no
# auditable requirements and are deliberately absent.
class Clause < ApplicationRecord
  has_many :clause_adoptions, dependent: :destroy

  validates :code, presence: true, uniqueness: true
  validates :title, presence: true

  scope :top_level, -> { where(parent_code: nil) }
  scope :requirements, -> { where.not(parent_code: nil) }
  scope :ordered, -> { order(:position) }

  def children = Clause.where(parent_code: code).ordered
  def parent = parent_code && Clause.find_by(code: parent_code)
  def reference = "Clause #{code}"

  def purpose = guidance["purpose"]
  def steps = guidance.fetch("steps", [])
  def evidence_examples = guidance.fetch("evidence_examples", [])

  has_many :clause_control_links, dependent: :destroy
  has_many :controls, through: :clause_control_links

  # Annex A is the catalogue you check your control selection against under
  # clause 6.1.3. That is a different relationship from the per-clause links
  # below, and is handled structurally rather than as 93 join rows.
  SELECTS_CONTROLS = "6.1.3".freeze

  def selects_controls? = code == SELECTS_CONTROLS
end
