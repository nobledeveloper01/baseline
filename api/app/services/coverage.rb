# Coverage is reported three ways, and each number is lower than the last.
#
#   implemented  what a client puts on a slide
#   evidenced    implemented, with evidence attached that has not expired
#   verifiable   evidenced, and the source of that evidence is still reporting
#
# The third number is the one this product exists for. Automated evidence is
# only as good as the pipeline that produced it, and a pipeline can die
# quietly: a token expires, a permission is revoked, a job stops being
# scheduled. Every dashboard in this category keeps rendering the last good
# result. Here the number falls, and the connector that caused the fall is
# named.
class Coverage
  def initialize(adoptions, as_of: Time.current)
    @adoptions = adoptions
    @as_of = as_of
  end

  def as_json
    in_scope = @adoptions.reject { |a| a.status == "not_applicable" }
    implemented = in_scope.select { |a| a.status == "implemented" }
    evidenced = implemented.select { |a| a.evidenced?(as_of: @as_of.to_date) }
    verifiable = evidenced.select { |a| a.verifiable?(as_of: @as_of) }

    {
      in_scope: in_scope.size,
      implemented: implemented.size,
      evidenced: evidenced.size,
      verifiable: verifiable.size,
      implemented_pct: pct(implemented.size, in_scope.size),
      evidenced_pct: pct(evidenced.size, in_scope.size),
      verifiable_pct: pct(verifiable.size, in_scope.size),
      unevidenced_controls: (implemented - evidenced).map { |a| a.control.reference },
      # Named, because "your number dropped" is not actionable and
      # "your GitHub connector last reported 9 days ago" is.
      unverifiable_controls: (evidenced - verifiable).map do |a|
        {
          control: a.control.reference,
          reason: stale_sources(a)
        }
      end
    }
  end

  private

  def stale_sources(adoption)
    adoption.evidences
            .select { |e| e.verification_state(as_of: @as_of) == :unverifiable }
            .map { |e| e.connector&.name }
            .compact.uniq
  end

  def pct(n, total) = total.zero? ? 0.0 : (n * 100.0 / total).round(1)
end
