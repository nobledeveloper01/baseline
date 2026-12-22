module Api
  module V1
    class EvidencesController < ApplicationController
      PAGE = 25
      PROBLEM_VERDICTS = [ "would be rejected", "needs work" ].freeze

      def index
        authorize Evidence

        # Assessed once, here, and the result carried through to filtering,
        # counting and serialising. Computing it again per stage would be
        # three passes over the same judgement.
        #
        # This loads the tenant's evidence to grade it, rather than paging in
        # the database first. The verdict is not a column and cannot become
        # one: it depends on the control's evidence specification *and* on
        # today's date, so a stored copy would be wrong by the next morning
        # unless a job rewrote every row nightly. Expressing the rule in SQL
        # as well as in Ruby would mean two copies of it, drifting apart.
        #
        # Stated plainly because it is a real limit: this is fine for the
        # hundreds or low thousands of artefacts a tenant accumulates, and it
        # is not fine for millions. The fix at that point is a nightly
        # materialised verdict with the date dependency made explicit, not a
        # clever query.
        assessed = assess(filtered(policy_scope(Evidence)))

        # The breakdown describes the live/expiring selection, not the
        # verdict slice, so the banner can say how many would be rejected
        # while the reader is looking at something else.
        summary = tally(assessed)

        shown = filter_by_verdict(assessed)
        total = shown.size
        pages = [ (total / PAGE.to_f).ceil, 1 ].max
        page = params[:page].to_i.clamp(1, pages)

        render json: {
          evidences: shown[(page - 1) * PAGE, PAGE].to_a
                       .map { |evidence, assessment| serialize(evidence, assessment) },
          summary: summary,
          page: page, pages: pages, total: total, per_page: PAGE
        }
      end

      def create
        authorize Evidence
        adoption = policy_scope(ControlAdoption).find(params[:control_adoption_id])
        evidence = adoption.evidences.new(evidence_params)
        evidence.collected_by = Current.user
        evidence.tenant = Current.tenant
        evidence.save!
        AuditEvent.record!(
          action: "evidence.attached", subject: evidence,
          changeset: { control: adoption.control.reference, title: evidence.title }
        )
        render json: { evidence: serialize(evidence) }, status: :created
      end

      def destroy
        evidence = policy_scope(Evidence).find(params[:id])
        authorize evidence
        # The audit event is written before the row goes, and it is not
        # cascaded by the delete: the record of a removal outlives the record.
        AuditEvent.record!(
          action: "evidence.removed", subject: evidence,
          changeset: { title: evidence.title,
                       control: evidence.control_adoption.control.reference }
        )
        evidence.destroy!
        head :no_content
      end

      private

      def filtered(scope)
        # Three associations, each of which was a query per artefact:
        # evidence_requirements because the assessment reaches for them,
        # connector because the serialiser names it, and framework because a
        # control's reference is its framework's code plus its own. A query
        # per artefact is invisible with forty of them and ruinous with four
        # thousand, which is why the cost is asserted in a test rather than
        # left to be noticed.
        scope = scope.includes(
          :collected_by, :connector,
          control_adoption: { control: [ :framework, :evidence_requirements ] }
        )
        scope = scope.live if params[:live] == "true"
        if params[:expiring_within].present?
          scope = scope.expiring_within(params[:expiring_within].to_i)
        end

        # Ordered in the database so the page boundaries mean something.
        # Newest first: the question asked of this screen is usually about
        # what has just been collected, or what is about to lapse.
        scope.order(collected_on: :desc, id: :desc)
      end

      def assess(scope) = scope.map { |evidence| [ evidence, evidence.assessment ] }

      def filter_by_verdict(assessed)
        return assessed unless params[:verdict] == "problems"

        assessed.select { |_, assessment| PROBLEM_VERDICTS.include?(assessment.verdict) }
      end

      def tally(assessed)
        counts = assessed.group_by { |_, a| a.verdict }.transform_values(&:size)
        { total: assessed.size,
          rejected: counts["would be rejected"].to_i,
          needs_work: counts["needs work"].to_i,
          meets: counts["meets the specification"].to_i,
          no_specification: counts["no specification"].to_i }
      end

      def serialize(e, assessment = e.assessment)
        {
          id: e.id, title: e.title, kind: e.kind,
          collected_on: e.collected_on, expires_on: e.expires_on,
          expired: e.expired?,
          verification_state: e.verification_state.to_s,
          control: e.control_adoption.control.reference,
          collected_by: e.collected_by&.name,
          source: e.source,
          connector: e.connector&.name,
          attestation: {
            approved_by: e.approved_by, approved_on: e.approved_on,
            period_start: e.period_start, period_end: e.period_end,
            population_size: e.population_size, sample_size: e.sample_size,
            source_system: e.source_system
          },
          # Whether this artefact would survive contact with an auditor, and
          # why not. The whole point of holding the attestation fields above
          # is that this question becomes answerable.
          assessment: assessment.as_json
        }
      end

      def evidence_params
        params.expect(evidence: %i[title kind storage_key checksum
                                   collected_on expires_on
                                   approved_by approved_on
                                   period_start period_end
                                   population_size sample_size source_system])
      end
    end
  end
end
