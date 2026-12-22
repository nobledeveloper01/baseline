require "rails_helper"

# Clauses and Annex A controls are not independent. These examples cover the
# consequence that matters: a clause cannot honestly be established while the
# control that delivers it is not.
RSpec.describe "clause and control linkage" do
  let(:tenant) { create(:tenant) }
  before { Current.tenant = tenant }
  after { Current.tenant = nil }

  let(:iso) { create(:framework, code: "ISO27001") }

  def satisfied_clause(clause_code, control_code, clause_status:, control_status:,
                       relation: "satisfies", evidenced: true)
    clause = Clause.find_or_create_by!(code: clause_code) do |c|
      c.title = "Clause #{clause_code}"
      c.parent_code = clause_code.split(".").first
      c.guidance = { "steps" => [ "establish it" ] }
    end
    control = create(:control, framework: iso, code: control_code)
    ClauseControlLink.create!(clause:, control:, relation:,
                              note: "linked for the test")
    adoption = create(:control_adoption, control:, status: control_status)
    if evidenced && control_status == "implemented"
      create(:evidence, control_adoption: adoption,
                        collected_on: Date.current,
                        expires_on: 1.year.from_now.to_date)
    end
    create(:clause_adoption, clause:, status: clause_status)
  end

  def contradictions
    # Keep the mandatory clauses out of the way so the output under test is
    # only the contradiction check.
    Iso::Readiness.new.as_json[:contradictions]
  end

  it "flags a clause claimed established while its control is not implemented" do
    satisfied_clause("7.2", "A.6.3", clause_status: "established",
                                     control_status: "partial")

    found = contradictions
    expect(found.size).to eq(1)
    expect(found.first[:reference]).to eq("Clause 7.2")
    expect(found.first[:why]).to include("A.6.3 is marked partial")
    expect(found.first[:action]).to include("implement and evidence A.6.3")
  end

  it "flags a clause whose control is implemented but unevidenced" do
    satisfied_clause("9.1", "A.8.16", clause_status: "verified",
                                      control_status: "implemented",
                                      evidenced: false)

    expect(contradictions.first[:why])
      .to include("A.8.16 is implemented but has no unexpired evidence")
  end

  it "says nothing when the control genuinely backs the clause" do
    satisfied_clause("10.2", "A.5.27", clause_status: "established",
                                       control_status: "implemented")
    expect(contradictions).to be_empty
  end

  it "does not flag a clause that is not yet claimed" do
    # Nothing is being asserted, so there is nothing to contradict. The gap
    # is reported elsewhere as an ordinary outstanding requirement.
    satisfied_clause("7.2", "A.6.3", clause_status: "in_progress",
                                     control_status: "not_implemented")
    expect(contradictions).to be_empty
  end

  it "does not flag a supporting control, only a satisfying one" do
    # A supporting control contributes without discharging the clause.
    # Treating it as a contradiction would produce a confident false finding.
    satisfied_clause("5.1", "A.5.4", clause_status: "established",
                                     control_status: "not_implemented",
                                     relation: "supports")
    expect(contradictions).to be_empty
  end

  it "does not flag a control excluded from scope" do
    clause = Clause.create!(code: "7.5.3", title: "Documented information",
                            parent_code: "7", guidance: {})
    control = create(:control, framework: iso, code: "A.5.33")
    ClauseControlLink.create!(clause:, control:, relation: "satisfies")
    create(:control_adoption, control:, status: "not_applicable",
                              applicable: false, justification: "out of scope")
    create(:clause_adoption, clause:, status: "established")

    expect(contradictions).to be_empty
  end
end
