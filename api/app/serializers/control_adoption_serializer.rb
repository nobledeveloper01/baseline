class ControlAdoptionSerializer
  def initialize(adoption) = @adoption = adoption

  def as_json
    control = @adoption.control
    {
      id: @adoption.id,
      control: {
        id: control.id,
        reference: control.reference,
        code: control.code,
        title: control.title,
        category: control.category,
        theme: control.theme,
        framework: control.framework.code,
        # The guidance is what turns a list of failures into a list of tasks.
        # Sent with the row rather than behind a second request: a reader who
        # has to click to find out what a control means mostly will not.
        purpose: control.purpose,
        guidance: {
          steps: control.guidance_steps,
          evidence_examples: control.evidence_examples,
          pitfalls: control.pitfalls
        },
        guided: control.guided?,
        # What evidence for this control has to be, not merely examples of
        # it. Sent with the control because the moment to read a
        # specification is before collecting, not after it is rejected.
        evidence_specs: control.evidence_requirements.map do |r|
          {
            artefact_type: r.artefact_type, summary: r.summary,
            must_show: r.must_show, rejection_reasons: r.rejection_reasons,
            validity_days: r.validity_days,
            requires: {
              approval: r.requires_approval, period: r.requires_period,
              sample: r.requires_sample, source_system: r.requires_source_system
            }
          }
        end
      },
      status: @adoption.status,
      applicable: @adoption.applicable,
      justification: @adoption.justification,
      owner: @adoption.owner && { id: @adoption.owner.id, name: @adoption.owner.name },
      last_reviewed_on: @adoption.last_reviewed_on,
      review_due_on: @adoption.review_due_on,
      review_overdue: @adoption.review_overdue?,
      evidence_count: @adoption.evidences.size,
      evidenced: @adoption.evidenced?,
      # Distinct from evidenced: the evidence exists and has not expired, but
      # the source that produced it has stopped reporting.
      verifiable: @adoption.verifiable?,
      unverifiable: @adoption.unverifiable?
    }
  end
end
