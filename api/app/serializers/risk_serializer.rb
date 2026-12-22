class RiskSerializer
  def initialize(risk, detailed: false)
    @risk = risk
    @detailed = detailed
  end

  def as_json
    base = {
      id: @risk.id, reference: @risk.reference, title: @risk.title,
      category: @risk.category, status: @risk.status,
      treatment: @risk.treatment,
      inherent: { likelihood: @risk.inherent_likelihood,
                  impact: @risk.inherent_impact, score: @risk.inherent_score },
      residual: { likelihood: @risk.residual_likelihood,
                  impact: @risk.residual_impact, score: @risk.residual_score },
      effective_score: @risk.effective_score, band: @risk.band,
      owner: @risk.owner && { id: @risk.owner.id, name: @risk.owner.name },
      review_due_on: @risk.review_due_on
    }
    return base unless @detailed

    base.merge(
      description: @risk.description,
      controls: @risk.control_adoptions.map do |a|
        { id: a.id, reference: a.control.reference, title: a.control.title,
          status: a.status, evidenced: a.evidenced? }
      end
    )
  end
end
