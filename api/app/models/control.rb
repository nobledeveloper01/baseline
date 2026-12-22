class Control < ApplicationRecord
  belongs_to :framework
  has_many :control_adoptions, dependent: :destroy

  has_many :outgoing_mappings, class_name: "ControlMapping",
    foreign_key: :source_control_id, inverse_of: :source_control,
    dependent: :destroy
  has_many :incoming_mappings, class_name: "ControlMapping",
    foreign_key: :target_control_id, inverse_of: :target_control,
    dependent: :destroy

  validates :code, presence: true, uniqueness: { scope: :framework_id }
  validates :title, presence: true

  scope :in_category, ->(c) { where(category: c) }

  # Controls in other frameworks that cover the same ground, in both
  # directions. Mappings are stored once and read symmetrically so that
  # "ISO A.5.7 maps to CIS 13.1" does not have to be entered twice.
  def equivalents
    Control.where(id: outgoing_mappings.select(:target_control_id))
           .or(Control.where(id: incoming_mappings.select(:source_control_id)))
  end

  def reference = "#{framework.code} #{code}"

  THEMES = %w[organizational people physical technological].freeze

  validates :theme, inclusion: { in: THEMES }, allow_nil: true

  scope :by_theme, ->(theme) { where(theme:) }

  def guidance_steps = guidance.fetch("steps", [])
  def evidence_examples = guidance.fetch("evidence_examples", [])
  def pitfalls = guidance.fetch("pitfalls", [])

  # Whether this control carries implementation guidance at all. Surfaced so
  # the UI can be honest about which catalogues are annotated and which are
  # bare code-and-title imports, rather than implying uniform depth.
  def guided? = guidance_steps.any?

  has_many :clause_control_links, dependent: :destroy
  has_many :clauses, through: :clause_control_links

  has_many :evidence_requirements, dependent: :destroy
end
