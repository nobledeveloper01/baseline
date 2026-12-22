require "rails_helper"

RSpec.describe Iso::Readiness do
  let(:tenant) { create(:tenant) }
  before { Current.tenant = tenant }
  after { Current.tenant = nil }

  let(:iso) { create(:framework, code: "ISO27001") }

  def clause(code, status:, title: "Requirement #{code}")
    c = Clause.find_or_create_by!(code:) do |x|
      x.title = title
      x.parent_code = code.split(".").first
      x.guidance = { "purpose" => "why #{code}", "steps" => [ "do #{code}" ] }
    end
    create(:clause_adoption, clause: c, status:)
  end

  it "calls an organisation not ready when a mandatory clause is unmet, " \
     "however good its control coverage is" do
    # Every Annex A control implemented and evidenced...
    control = create(:control, framework: iso, code: "A.5.1")
    adoption = create(:control_adoption, control:, status: "implemented")
    create(:evidence, control_adoption: adoption,
                      collected_on: Date.current, expires_on: 1.year.from_now.to_date)

    # ...but no internal audit has ever been run.
    clause("9.2.1", status: "not_started", title: "Internal audit")

    json = described_class.new.as_json

    expect(json[:verdict]).to start_with("not ready")

    audit = json[:blockers].find { |b| b[:reference] == "Clause 9.2.1" }
    expect(audit[:why]).to include("never been audited")
    expect(audit[:status]).to eq("not_started")

    # A mandatory clause with no adoption row at all is also a blocker, not
    # an absence: silence is not evidence of compliance.
    missing = json[:blockers].find { |b| b[:reference] == "Clause 4.3" }
    expect(missing[:status]).to eq("missing")
  end

  it "treats a verified clause as satisfying the requirement" do
    described_class::HARD_BLOCKERS.each_key { |code| clause(code, status: "verified") }
    expect(described_class.new.as_json[:blockers]).to be_empty
  end

  it "does not accept in_progress as satisfying a mandatory clause" do
    described_class::HARD_BLOCKERS.each_key { |code| clause(code, status: "established") }
    ClauseAdoption.joins(:clause).find_by(clauses: { code: "9.3.1" })
                  .update!(status: "in_progress")

    refs = described_class.new.as_json[:blockers].map { |b| b[:reference] }
    expect(refs).to eq([ "Clause 9.3.1" ])
  end

  it "reports a control implemented without evidence, with what to collect" do
    described_class::HARD_BLOCKERS.each_key { |code| clause(code, status: "verified") }
    control = create(:control, framework: iso, code: "A.8.13",
                               guidance: { "evidence_examples" => [ "Restore test reports" ] })
    create(:control_adoption, control:, status: "implemented")

    json = described_class.new.as_json
    gap = json[:control_gaps].first

    expect(gap[:reference]).to eq("A.8.13")
    expect(gap[:action]).to include("Restore test reports")
    expect(json[:verdict]).to include("implemented without evidence")
  end

  it "ignores controls excluded from scope" do
    described_class::HARD_BLOCKERS.each_key { |code| clause(code, status: "verified") }
    control = create(:control, framework: iso, code: "A.7.4")
    create(:control_adoption, control:, status: "not_applicable",
                              applicable: false, justification: "No premises in scope")

    json = described_class.new.as_json
    expect(json[:control_gaps]).to be_empty
    expect(json[:verdict]).to eq("no blocking gaps found")
  end
end
