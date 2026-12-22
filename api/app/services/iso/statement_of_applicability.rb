module Iso
  # The Statement of Applicability.
  #
  # This is the central document of an ISO 27001 certification: for every one
  # of the 93 Annex A controls, whether it applies to you, why, and what you
  # have done about it. An auditor opens it before anything else, and reads
  # the exclusions first.
  #
  # Two things make an SoA fail, and both are structural rather than a matter
  # of effort: a control missing from it altogether, and a control excluded
  # without a recorded justification. The schema already refuses the second
  # (a check constraint, not a validation, so a console session cannot
  # bypass it). This service detects the first, by comparing the rows present
  # against the catalogue rather than trusting that they were all created.
  class StatementOfApplicability
    def initialize(tenant: Current.tenant)
      @tenant = tenant
    end

    def as_json
      framework = Framework.find_by(code: "ISO27001")
      return { error: "ISO27001 framework not loaded" } if framework.nil?

      catalogue = Control.where(framework:).order(:code).to_a
      adoptions = ControlAdoption.where(control_id: catalogue.map(&:id))
                                 .includes(:control, :owner, :evidences)
                                 .index_by(&:control_id)

      rows = catalogue.map { |control| row(control, adoptions[control.id]) }

      {
        framework: framework.name,
        tenant: @tenant.name,
        generated_at: Time.current,
        total_controls: catalogue.size,
        applicable: rows.count { |r| r[:applicable] },
        excluded: rows.count { |r| !r[:applicable] },
        implemented: rows.count { |r| r[:status] == "implemented" },
        # The completeness check. A missing row is invisible in any view that
        # iterates over what exists rather than over what should exist.
        missing_rows: rows.count { |r| r[:status] == "MISSING" },
        exclusions: rows.reject { |r| r[:applicable] }
                        .map { |r| r.slice(:control, :title, :justification) },
        controls: rows
      }
    end

    private

    def row(control, adoption)
      if adoption.nil?
        return {
          control: control.code, title: control.title, theme: control.theme,
          applicable: true, status: "MISSING", justification: nil,
          note: "No Statement of Applicability entry exists for this control."
        }
      end

      {
        control: control.code,
        title: control.title,
        theme: control.theme,
        applicable: adoption.applicable,
        status: adoption.status,
        justification: adoption.justification,
        owner: adoption.owner&.name,
        evidence_count: adoption.evidences.size,
        evidenced: adoption.evidenced?,
        verifiable: adoption.verifiable?
      }
    end
  end
end
