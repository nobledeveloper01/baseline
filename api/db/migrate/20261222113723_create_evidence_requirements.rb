class CreateEvidenceRequirements < ActiveRecord::Migration[8.1]
  # What good evidence for a control actually looks like.
  #
  # Attaching a file is not evidence. An auditor rejects evidence for
  # specific, repeatable reasons: it is a screenshot with no date, it shows a
  # filtered view rather than the whole population, it covers one day of a
  # twelve-month period, nobody approved it, or it was generated the morning
  # of the audit. Those are checkable conditions, so they are modelled as
  # conditions rather than described in a guidance paragraph nobody reads.
  #
  # This is the difference between a tool that tracks whether evidence exists
  # and one that can say whether it will pass.
  def change
    create_table :evidence_requirements do |t|
      t.references :control, null: false, foreign_key: true
      t.string :artefact_type, null: false
      t.string :summary, null: false
      # Acceptance criteria: what the artefact must actually show.
      t.jsonb :must_show, null: false, default: []
      # Why auditors commonly reject this kind of evidence.
      t.jsonb :rejection_reasons, null: false, default: []
      # How long this kind of artefact stays current before it must be renewed.
      t.integer :validity_days, null: false, default: 365
      # Must carry a named approver and an approval date.
      t.boolean :requires_approval, null: false, default: false
      # Must cover a date range rather than a moment: the question for an
      # operating-effectiveness control is whether it worked throughout.
      t.boolean :requires_period, null: false, default: false
      # Must state the population it was drawn from and the sample size.
      t.boolean :requires_sample, null: false, default: false
      # Must name the system it came from, so it can be reproduced.
      t.boolean :requires_source_system, null: false, default: false
      t.timestamps
    end

    add_index :evidence_requirements, %i[control_id artefact_type], unique: true
    add_check_constraint :evidence_requirements,
      "validity_days BETWEEN 1 AND 3650",
      name: "evidence_requirements_validity_range"
  end
end
