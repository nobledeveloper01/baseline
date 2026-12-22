require "rails_helper"

# The numbers in these examples are small and deliberately hand-checkable.
# A gap calculation nobody can verify by counting on their fingers is a
# calculation an auditor will not accept.
RSpec.describe Coverage::Period do
  let(:tenant) { create(:tenant) }
  before { Current.tenant = tenant }
  after { Current.tenant = nil }

  let(:framework) { create(:framework) }
  let(:control) { create(:control, framework:, code: "A.5.1") }
  let(:adoption) { create(:control_adoption, control:, status: "implemented") }

  # A 31-day window: January.
  let(:from) { Date.new(2026, 1, 1) }
  let(:to) { Date.new(2026, 1, 31) }

  def evidence(collected, expires)
    create(:evidence, control_adoption: adoption,
                      collected_on: Date.new(2026, 1, collected),
                      expires_on: Date.new(2026, 1, expires))
  end

  def result
    described_class.new([ adoption.reload ], from:, to:).as_json[:controls].first
  end

  it "reports the whole window as a gap when there is no evidence" do
    expect(result).to include(covered_days: 0, gap_days: 31)
    expect(result[:gaps]).to eq([ { from:, to:, days: 31 } ])
  end

  it "counts a single interval inclusively" do
    evidence(10, 20) # the 10th to the 20th is 11 days
    expect(result).to include(covered_days: 11, gap_days: 20)
    expect(result[:gaps]).to eq([
      { from: Date.new(2026, 1, 1), to: Date.new(2026, 1, 9), days: 9 },
      { from: Date.new(2026, 1, 21), to: Date.new(2026, 1, 31), days: 11 }
    ])
  end

  it "merges overlapping evidence instead of double-counting it" do
    evidence(1, 15)
    evidence(10, 20) # overlaps the first by six days
    expect(result).to include(covered_days: 20, gap_days: 11)
  end

  it "treats back-to-back evidence as continuous" do
    # Expiring on the 15th and replaced on the 16th is not a real gap, and
    # reporting a one-day hole would train people to ignore the report.
    evidence(1, 15)
    evidence(16, 31)
    expect(result).to include(covered_days: 31, gap_days: 0)
    expect(result[:gaps]).to be_empty
  end

  it "reports the hole when renewal was genuinely late" do
    evidence(1, 10)
    evidence(14, 31) # the 11th, 12th and 13th were uncovered
    expect(result).to include(gap_days: 3)
    expect(result[:gaps]).to eq([
      { from: Date.new(2026, 1, 11), to: Date.new(2026, 1, 13), days: 3 }
    ])
  end

  it "clips evidence that extends beyond the window" do
    create(:evidence, control_adoption: adoption,
                      collected_on: Date.new(2025, 6, 1),
                      expires_on: Date.new(2027, 6, 1))
    expect(result).to include(covered_days: 31, gap_days: 0)
  end

  it "ignores evidence that falls entirely outside the window" do
    create(:evidence, control_adoption: adoption,
                      collected_on: Date.new(2025, 1, 1),
                      expires_on: Date.new(2025, 2, 1))
    expect(result).to include(covered_days: 0, gap_days: 31)
  end

  describe "the window-level figure" do
    it "measures control-days, not controls" do
      other = create(:control_adoption,
                     control: create(:control, framework:, code: "A.5.2"),
                     status: "implemented")
      evidence(1, 31) # first control fully covered
      create(:evidence, control_adoption: other,
                        collected_on: from, expires_on: Date.new(2026, 1, 16))

      json = described_class.new([ adoption.reload, other.reload ],
                                 from:, to:).as_json

      # 31 of 31 for one, 16 of 31 for the other: 47 of 62 control-days.
      expect(json[:control_days_covered_pct]).to eq(75.8)
      expect(json[:fully_covered]).to eq(1)
      expect(json[:controls_in_scope]).to eq(2)
      # Worst offender first, so the report opens on the work to be done.
      expect(json[:controls].first[:control]).to eq(other.control.reference)
    end
  end

  describe "guards" do
    it "rejects a backwards window" do
      expect { described_class.new([], from: to, to: from) }
        .to raise_error(described_class::InvalidWindow)
    end

    it "rejects a window large enough to be a denial of service" do
      expect { described_class.new([], from:, to: from + 20.years) }
        .to raise_error(described_class::WindowTooLarge)
    end
  end
end
