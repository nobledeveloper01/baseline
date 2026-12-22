require "rails_helper"

# Each example here is a reason real auditors reject evidence. The claim this
# file defends is that those reasons are checkable conditions rather than
# advice in a guidance paragraph.
RSpec.describe Evidence::Assessment do
  let(:tenant) { create(:tenant) }
  before { Current.tenant = tenant }
  after { Current.tenant = nil }

  let(:control) { create(:control, framework: create(:framework)) }
  let(:adoption) { create(:control_adoption, control:, status: "implemented") }

  def spec(**overrides)
    EvidenceRequirement.create!(
      control:, artefact_type: "approved_policy",
      summary: "An approved policy",
      must_show: [ "A named approver" ],
      rejection_reasons: [ "Marked draft" ],
      validity_days: 365,
      **overrides
    )
  end

  def evidence(**attrs)
    create(:evidence, control_adoption: adoption, kind: "approved_policy",
                      collected_on: Date.current - 10,
                      expires_on: Date.current + 300, **attrs)
  end

  describe "when nothing is specified" do
    it "says so rather than passing by default" do
      result = evidence.assessment.as_json
      expect(result[:verdict]).to eq("no specification")
      expect(result[:findings].first[:code]).to eq("no_specification")
    end
  end

  describe "approval" do
    it "rejects evidence that names no approver" do
      spec(requires_approval: true)
      result = evidence.assessment.as_json

      expect(result[:verdict]).to eq("would be rejected")
      expect(result[:findings].map { |f| f[:code] }).to include("unapproved")
      expect(result[:findings].first[:message]).to include("unapproved policy is a draft")
    end

    it "accepts evidence with an approver and a date" do
      spec(requires_approval: true)
      result = evidence(approved_by: "A. Mensah",
                        approved_on: Date.current - 12).assessment.as_json

      expect(result[:verdict]).to eq("meets the specification")
    end

    it "flags approval dated after collection as assembled for the audit" do
      spec(requires_approval: true)
      result = evidence(approved_by: "A. Mensah",
                        approved_on: Date.current - 2).assessment.as_json

      # Advisory, not blocking: the dates may simply be recorded loosely, so
      # it prompts a check rather than asserting bad faith.
      finding = result[:findings].find { |f| f[:code] == "approved_after_collection" }
      expect(finding[:severity]).to eq("advisory")
      expect(result[:verdict]).to eq("needs work")
    end
  end

  describe "freshness" do
    it "rejects evidence older than its artefact type allows, even when its " \
       "own expiry date has not passed" do
      spec(validity_days: 30)
      result = evidence(collected_on: Date.current - 200,
                        expires_on: Date.current + 300).assessment.as_json

      expect(result[:verdict]).to eq("would be rejected")
      codes = result[:findings].map { |f| f[:code] }
      expect(codes).to include("stale")
      expect(codes).not_to include("expired")
    end

    it "rejects expired evidence" do
      spec
      result = evidence(expires_on: Date.current - 1).assessment.as_json
      expect(result[:findings].map { |f| f[:code] }).to include("expired")
    end
  end

  describe "period coverage" do
    it "rejects a point-in-time artefact where a period is required" do
      spec(requires_period: true)
      expect(evidence.assessment.as_json[:findings].map { |f| f[:code] })
        .to include("no_period")
    end

    it "flags a period too short to show consistent operation" do
      spec(requires_period: true)
      result = evidence(period_start: Date.current - 5,
                        period_end: Date.current).assessment.as_json

      finding = result[:findings].find { |f| f[:code] == "short_period" }
      expect(finding[:message]).to include("6 days")
      expect(finding[:severity]).to eq("advisory")
    end
  end

  describe "sampling" do
    it "rejects a sample with no stated population" do
      spec(requires_sample: true)
      result = evidence.assessment.as_json

      expect(result[:verdict]).to eq("would be rejected")
      expect(result[:findings].first[:message])
        .to include("filtered view and a complete one look identical")
    end

    it "flags a sample too thin to rely on" do
      spec(requires_sample: true)
      result = evidence(population_size: 500, sample_size: 4).assessment.as_json

      expect(result[:findings].map { |f| f[:code] }).to include("thin_sample")
    end

    it "accepts 25 items from a large population" do
      spec(requires_sample: true)
      # 25 of 500 is 5%, below the 10% rule but at the absolute floor most
      # assessors apply, so it passes.
      result = evidence(population_size: 500, sample_size: 25).assessment.as_json
      expect(result[:verdict]).to eq("meets the specification")
    end
  end

  describe "what it refuses to judge" do
    it "returns the content criteria for a human instead of scoring them" do
      spec(must_show: [ "The scope it applies to" ],
           rejection_reasons: [ "Marked draft" ])
      result = evidence(approved_by: "A. Mensah",
                        approved_on: Date.current - 12).assessment.as_json

      # Nobody read the file. The criteria are handed back rather than
      # silently assumed satisfied, which would be the overclaim.
      expect(result[:manual_checks]).to eq([ "The scope it applies to" ])
      expect(result[:common_rejections]).to eq([ "Marked draft" ])
      expect(result[:verdict]).to eq("meets the specification")
    end
  end
end
