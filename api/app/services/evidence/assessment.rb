class Evidence
  # Grades one piece of evidence against the specification for its control.
  #
  # Every finding here corresponds to a reason real auditors reject evidence.
  # The point is that these are checkable: whether an artefact names its
  # approver, covers the audit period, states its population, or was produced
  # after the thing it claims to prove, are all facts the system already holds.
  #
  # What this cannot do is read the artefact. It cannot tell whether a policy
  # document actually says what it should, and it does not pretend to — the
  # `must_show` criteria are returned for a human to check, never scored.
  # Claiming to grade content nobody parsed would be the same overclaiming
  # this project exists to argue against.
  class Assessment
    Finding = Struct.new(:code, :severity, :message, keyword_init: true)

    def initialize(evidence, as_of: Date.current)
      @evidence = evidence
      @as_of = as_of
      @requirement = evidence.requirement
    end

    def as_json
      {
        evidence_id: @evidence.id,
        control: @evidence.control_adoption.control.code,
        artefact_type: @requirement&.artefact_type,
        # False when the record's kind did not name an artefact type, so the
        # control's primary specification was used instead. The assessment is
        # then indicative rather than exact, and says so rather than
        # presenting an approximation as a verdict.
        specification_matched: @evidence.specification_matched?,
        verdict: verdict,
        findings: findings.map(&:to_h),
        manual_checks: @requirement&.must_show || [],
        common_rejections: @requirement&.rejection_reasons || []
      }
    end

    def findings
      return [ no_specification ] if @requirement.nil?

      [ expiry_finding, staleness_finding, approval_finding, period_finding,
       sample_finding, source_finding, ordering_finding ].compact
    end

    def verdict
      return "no specification" if @requirement.nil?

      f = findings
      return "would be rejected" if f.any? { |x| x.severity == "blocking" }
      return "needs work" if f.any?

      "meets the specification"
    end

    private

    def no_specification
      Finding.new(code: "no_specification", severity: "info",
                  message: "No evidence specification is defined for this " \
                           "control, so this artefact cannot be assessed.")
    end

    def expiry_finding
      return if @evidence.expires_on.nil? || @evidence.expires_on >= @as_of

      Finding.new(code: "expired", severity: "blocking",
                  message: "Expired on #{@evidence.expires_on}. Expired " \
                           "evidence proves nothing about the current period.")
    end

    # Distinct from expiry: an artefact can sit inside its own stated expiry
    # while already older than this kind of artefact is allowed to be.
    def staleness_finding
      return if @evidence.collected_on.nil?

      age = (@as_of - @evidence.collected_on).to_i
      return if age <= @requirement.validity_days

      Finding.new(
        code: "stale", severity: "blocking",
        message: "Collected #{age} days ago. " \
                 "#{@requirement.artefact_type.tr('_', ' ').capitalize} evidence " \
                 "is treated as current for #{@requirement.validity_days} days."
      )
    end

    def approval_finding
      return unless @requirement.requires_approval
      return if @evidence.approved_by.present? && @evidence.approved_on.present?

      Finding.new(code: "unapproved", severity: "blocking",
                  message: "This artefact must carry a named approver and an " \
                           "approval date. An unapproved policy is a draft.")
    end

    def period_finding
      return unless @requirement.requires_period

      if @evidence.period_start.nil? || @evidence.period_end.nil?
        return Finding.new(
          code: "no_period", severity: "blocking",
          message: "This artefact must state the period it covers. A control " \
                   "assessed for operating effectiveness has to be shown " \
                   "working throughout the period, not on one day."
        )
      end

      days = (@evidence.period_end - @evidence.period_start).to_i + 1
      return if days >= 30

      Finding.new(code: "short_period", severity: "advisory",
                  message: "Covers #{days} day#{'s' unless days == 1}. A period " \
                           "this short rarely demonstrates that a control " \
                           "operated consistently.")
    end

    def sample_finding
      return unless @requirement.requires_sample

      if @evidence.population_size.nil? || @evidence.sample_size.nil?
        return Finding.new(
          code: "no_population", severity: "blocking",
          message: "This artefact must state the population it was drawn from " \
                   "and the sample size. A filtered view and a complete one " \
                   "look identical once exported."
        )
      end

      return if @evidence.population_size.zero?

      coverage = @evidence.sample_size * 100.0 / @evidence.population_size
      return if coverage >= 10 || @evidence.sample_size >= 25

      Finding.new(code: "thin_sample", severity: "advisory",
                  message: "Sample of #{@evidence.sample_size} from " \
                           "#{@evidence.population_size} (#{coverage.round(1)}%). " \
                           "Most assessors expect 10% or 25 items, whichever " \
                           "is smaller.")
    end

    def source_finding
      return unless @requirement.requires_source_system
      return if @evidence.source_system.present?

      Finding.new(code: "no_source", severity: "advisory",
                  message: "Name the system this came from. Evidence that " \
                           "cannot be reproduced from a named source is hard " \
                           "to re-verify.")
    end

    # Evidence assembled after the fact to satisfy an audit.
    def ordering_finding
      return if @evidence.approved_on.nil? || @evidence.collected_on.nil?
      return if @evidence.approved_on <= @evidence.collected_on

      Finding.new(code: "approved_after_collection", severity: "advisory",
                  message: "Approved on #{@evidence.approved_on}, after it was " \
                           "collected on #{@evidence.collected_on}. Check the " \
                           "dates: this pattern usually means the artefact was " \
                           "assembled for the audit rather than produced " \
                           "during normal operation.")
    end
  end
end
