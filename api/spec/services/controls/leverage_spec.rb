require "rails_helper"

RSpec.describe Controls::Leverage do
  let(:tenant) { create(:tenant) }
  before { Current.tenant = tenant }
  after { Current.tenant = nil }

  let(:iso) { create(:framework, code: "ISO27001") }
  let(:nist) { create(:framework, code: "NISTCSF") }
  let(:cis) { create(:framework, code: "CISV8") }

  def adoption(framework, code, status: "not_implemented")
    create(:control_adoption,
           control: create(:control, framework:, code:), status:)
  end

  it "ranks a control by how many frameworks one piece of work advances" do
    a = adoption(iso, "A.8.8")
    b = adoption(nist, "ID.RA-01")
    c = adoption(cis, "7.1")
    ControlMapping.create!(source_control: a.control, target_control: b.control,
                           relation: "equivalent")
    ControlMapping.create!(source_control: a.control, target_control: c.control,
                           relation: "partial")

    json = described_class.new([ a, b, c ]).as_json
    top = json[:controls].first

    expect(top[:control]).to eq(a.control.reference)
    expect(top[:frameworks_advanced]).to eq(3)
    expect(top[:equivalent].map { |m| m[:control] }).to eq([ b.control.reference ])
    expect(top[:partial].map { |m| m[:control] }).to eq([ c.control.reference ])
  end

  it "never sums partial overlaps into the equivalent count" do
    a = adoption(iso, "A.5.1")
    b = adoption(nist, "GV.OC-01")
    ControlMapping.create!(source_control: a.control, target_control: b.control,
                           relation: "partial")

    row = described_class.new([ a, b ]).as_json[:controls].first
    # Reported as leverage, but the partial relation is kept visible so a
    # reader does not mistake it for equivalence.
    expect(row[:equivalent]).to be_empty
    expect(row[:partial].first).to eq({ control: b.control.reference,
                                        status: "not_implemented" })
  end

  it "ignores mapped controls that are already implemented" do
    a = adoption(iso, "A.8.2")
    b = adoption(nist, "PR.AA-05", status: "implemented")
    ControlMapping.create!(source_control: a.control, target_control: b.control,
                           relation: "equivalent")

    # Nothing is advanced by work already done, so this is not leverage.
    expect(described_class.new([ a, b ]).as_json[:controls]).to be_empty
  end

  it "leaves out controls that are already implemented" do
    a = adoption(iso, "A.8.3", status: "implemented")
    b = adoption(nist, "PR.AA-01")
    ControlMapping.create!(source_control: a.control, target_control: b.control,
                           relation: "equivalent")

    json = described_class.new([ a, b ]).as_json

    # Neither appears as leverage: a is done, and b's only peer is a, so
    # implementing b advances nothing that is not already advanced.
    expect(json[:controls]).to be_empty

    # But b is claimable — the work exists under ISO and nobody has claimed
    # it under NIST. That is a review, not a project.
    expect(json[:claimable].map { |r| r[:control] })
      .to eq([ b.control.reference ])
    expect(json[:claimable].first[:satisfied_by].first[:control])
      .to eq(a.control.reference)
  end

  it "does not call a partial overlap claimable" do
    a = adoption(iso, "A.8.4", status: "implemented")
    b = adoption(nist, "PR.AA-02")
    ControlMapping.create!(source_control: a.control, target_control: b.control,
                           relation: "partial")

    # A partial overlap does not satisfy anything on its own, and saying it
    # does is how a programme ends up confidently non-compliant.
    expect(described_class.new([ a, b ]).as_json[:claimable]).to be_empty
  end

  it "reads mappings in both directions" do
    a = adoption(iso, "A.5.7")
    b = adoption(nist, "ID.RA-10")
    # Recorded source to target, but implementing the target advances the
    # source just as much.
    ControlMapping.create!(source_control: a.control, target_control: b.control,
                           relation: "equivalent")

    refs = described_class.new([ a, b ]).as_json[:controls].map { |r| r[:control] }
    expect(refs).to contain_exactly(a.control.reference, b.control.reference)
  end
end
