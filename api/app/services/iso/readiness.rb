module Iso
  # Can this organisation pass a certification audit, and if not, what is
  # actually stopping it?
  #
  # Coverage percentages do not answer that. An organisation at 95% of Annex
  # A still fails if it has never run an internal audit, because clause 9.2
  # is a requirement and Annex A is a menu. So readiness is assessed against
  # the clauses first and the controls second, and the output is an ordered
  # list of blockers rather than a score.
  #
  # The ordering is deliberate: mandatory clause gaps outrank control gaps,
  # because no amount of control work removes them.
  class Readiness
    # Clauses that cannot be partially satisfied without failing. These are
    # the ones first-time applicants most often arrive without.
    HARD_BLOCKERS = {
      "4.3" => "The ISMS scope must be defined and documented. Everything else is assessed against it.",
      "6.1.2" => "A documented, repeatable risk assessment process is required.",
      "6.1.3" => "A risk treatment plan and a Statement of Applicability are required.",
      "9.2.1" => "An internal audit must have been performed. An ISMS that has never been audited cannot be certified.",
      "9.2.2" => "An internal audit programme must exist, with impartial auditors.",
      "9.3.1" => "A management review must have been held by top management.",
      "9.3.2" => "The management review must have covered the required inputs.",
      "10.2" => "A process for nonconformity and corrective action is required."
    }.freeze

    def initialize(tenant: Current.tenant)
      @tenant = tenant
    end

    def as_json
      clause_rows = ClauseAdoption.includes(:clause).to_a
      by_code = clause_rows.index_by { |a| a.clause.code }

      blockers = hard_blockers(by_code)
      clause_gaps = soft_clause_gaps(clause_rows, blockers)
      control_gaps = control_blockers

      contradictions = contradictions(clause_rows)

      {
        tenant: @tenant.name,
        assessed_at: Time.current,
        # Stated as a judgement, not a percentage, because a percentage
        # invites the reader to feel 80% ready when a single missing
        # internal audit means not ready at all.
        verdict: verdict(blockers, clause_gaps, control_gaps),
        clause_summary: summarise(clause_rows),
        blockers: blockers,
        # A clause claimed as established while the control that actually
        # delivers it is not. Listed ahead of ordinary gaps because it is a
        # different kind of problem: not work outstanding, but a claim the
        # evidence does not support. An auditor who finds one stops trusting
        # the rest of the self-assessment.
        contradictions: contradictions,
        clause_gaps: clause_gaps,
        control_gaps: control_gaps,
        next_actions: (blockers + contradictions + clause_gaps + control_gaps)
                        .first(8).map { |b| b[:action] }.compact
      }
    end

    private

    # Only `satisfies` links are acted on. A `supports` link means the control
    # contributes without discharging the clause, and treating that as a
    # contradiction would generate confident false findings — the failure
    # mode this whole project argues against.
    def contradictions(clause_rows)
      claimed = clause_rows.select { |a| %w[established verified].include?(a.status) }
      return [] if claimed.empty?

      links = ClauseControlLink.satisfying
                               .where(clause_id: claimed.map(&:clause_id))
                               .includes(:control, :clause)
      return [] if links.empty?

      adoptions = ControlAdoption.where(control_id: links.map(&:control_id))
                                 .includes(:control, :evidences)
                                 .index_by(&:control_id)

      links.filter_map do |link|
        adoption = adoptions[link.control_id]
        next if adoption.nil?
        next unless adoption.applicable

        problem =
          if adoption.status != "implemented"
            "is marked #{adoption.status.tr('_', ' ')}"
          elsif !adoption.evidenced?
            "is implemented but has no unexpired evidence"
          end
        next if problem.nil?

        clause_status = claimed.find { |a| a.clause_id == link.clause_id }.status

        {
          severity: "contradiction", kind: "clause",
          reference: link.clause.reference,
          title: link.clause.title,
          status: clause_status,
          why: "#{link.clause.reference} is recorded as #{clause_status}, but " \
               "#{link.control.code} #{problem}. #{link.note}",
          action: "Either implement and evidence #{link.control.code}, or " \
                  "correct the status of #{link.clause.reference}."
        }
      end
    end

    def hard_blockers(by_code)
      HARD_BLOCKERS.filter_map do |code, why|
        adoption = by_code[code]
        next if adoption && %w[established verified].include?(adoption.status)

        clause = adoption&.clause || Clause.find_by(code: code)
        {
          severity: "blocker",
          kind: "clause",
          reference: "Clause #{code}",
          title: clause&.title,
          status: adoption&.status || "missing",
          why: why,
          action: first_step(clause) || "Establish clause #{code}."
        }
      end
    end

    def soft_clause_gaps(clause_rows, blockers)
      blocked = blockers.map { |b| b[:reference] }.to_set

      clause_rows.reject { |a| %w[established verified].include?(a.status) }
                 .reject { |a| blocked.include?("Clause #{a.clause.code}") }
                 .sort_by { |a| a.clause.position }
                 .map do |a|
        {
          severity: "gap", kind: "clause",
          reference: a.clause.reference, title: a.clause.title,
          status: a.status,
          why: a.clause.purpose,
          action: first_step(a.clause)
        }
      end
    end

    # A control that is applicable, claimed implemented, and has nothing
    # behind it. Reported separately from "not implemented", because the
    # remedy differs: one needs work done, the other needs work evidenced,
    # and the second is both cheaper and more likely to be a surprise.
    def control_blockers
      adoptions = ControlAdoption.includes(:control, :evidences)
                                 .where(applicable: true)
                                 .select { |a| a.control.framework.code == "ISO27001" }

      adoptions.filter_map do |a|
        next unless a.status == "implemented"
        next if a.evidenced?

        {
          severity: "gap", kind: "control",
          reference: a.control.code, title: a.control.title,
          status: "implemented without evidence",
          why: "Marked implemented, but no unexpired evidence is attached. " \
               "An auditor will ask to see it.",
          action: evidence_hint(a.control)
        }
      end
    end

    def first_step(clause)
      clause&.steps&.first
    end

    def evidence_hint(control)
      examples = control.evidence_examples
      return "Attach evidence for #{control.code}." if examples.empty?

      "Collect for #{control.code}: #{examples.first(2).join('; ')}."
    end

    def summarise(rows)
      counts = rows.group_by(&:status).transform_values(&:size)
      ClauseAdoption::STATUSES.to_h { |s| [ s, counts.fetch(s, 0) ] }
    end

    def verdict(blockers, clause_gaps, control_gaps)
      return "not ready: #{blockers.size} mandatory requirement(s) unmet" if blockers.any?
      return "not ready: #{clause_gaps.size} management system gap(s)" if clause_gaps.any?
      return "evidence gaps: #{control_gaps.size} control(s) implemented without evidence" if control_gaps.any?

      "no blocking gaps found"
    end
  end
end
