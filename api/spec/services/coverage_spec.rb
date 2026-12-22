require "rails_helper"

RSpec.describe Coverage do
  let(:tenant) { create(:tenant) }
  let(:framework) { create(:framework) }

  before { Current.tenant = tenant }

  def adoption(status, code:, evidence: nil)
    control = create(:control, framework: framework, code: code)
    a = create(:control_adoption, control: control, status: status)
    create(:evidence, control_adoption: a, **evidence) if evidence
    a
  end

  it "reports nothing for an empty set" do
    expect(described_class.new([]).as_json)
      .to include(in_scope: 0, implemented_pct: 0.0, evidenced_pct: 0.0)
  end

  it "excludes not_applicable controls from the denominator" do
    set = [
      adoption("implemented", code: "A.1", evidence: {}),
      adoption("not_applicable", code: "A.2")
    ]

    expect(described_class.new(set).as_json)
      .to include(in_scope: 1, implemented: 1, implemented_pct: 100.0)
  end

  # The distinction the product exists to make.
  it "counts an implemented control with no evidence as implemented but not evidenced" do
    set = [
      adoption("implemented", code: "A.1", evidence: {}),
      adoption("implemented", code: "A.2")
    ]
    result = described_class.new(set).as_json

    expect(result).to include(
      in_scope: 2, implemented: 2, evidenced: 1,
      implemented_pct: 100.0, evidenced_pct: 50.0
    )
    expect(result[:unevidenced_controls]).to eq([ "#{framework.code} A.2" ])
  end

  it "treats expired evidence as no evidence" do
    set = [
      adoption("implemented", code: "A.1",
               evidence: { collected_on: 1.year.ago.to_date,
                           expires_on: 1.month.ago.to_date })
    ]
    result = described_class.new(set).as_json

    expect(result).to include(implemented: 1, evidenced: 0,
                              implemented_pct: 100.0, evidenced_pct: 0.0)
  end

  it "never reports an evidenced percentage above the implemented one" do
    set = %w[implemented partial not_implemented implemented].each_with_index.map do |s, i|
      adoption(s, code: "A.#{i}", evidence: i.even? ? {} : nil)
    end
    result = described_class.new(set).as_json

    expect(result[:evidenced_pct]).to be <= result[:implemented_pct]
  end

  it "rounds percentages to one decimal place" do
    set = (1..3).map { |i| adoption(i == 1 ? "implemented" : "partial", code: "A.#{i}") }

    expect(described_class.new(set).as_json[:implemented_pct]).to eq(33.3)
  end
end
