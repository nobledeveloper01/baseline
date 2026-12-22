require "rails_helper"
require Rails.root.join("db/seed_data/evidence_archetypes")
require Rails.root.join("db/seed_data/framework_evidence_rules")

# These rules are catalogue data, but a mistake in them is silent and
# damaging: an archetype name misspelled in an `except` list does not raise,
# it just fails to exempt, and the app then tells somebody their information
# security policy must state the period it covers. That is the kind of
# confidently wrong output this project exists to argue against, so the data
# is checked rather than trusted.
RSpec.describe "evidence specification rules" do
  it "only exempts archetypes that exist" do
    FRAMEWORK_RULES.each do |framework, rules|
      rules.fetch(:except, []).each do |name|
        expect(ARCHETYPES).to have_key(name.to_sym),
          "#{framework} exempts '#{name}', which is not an archetype. " \
          "The exemption would silently do nothing."
      end
    end
  end

  it "only forces attributes the model actually has" do
    allowed = %i[requires_approval requires_period requires_sample
                 requires_source_system]

    FRAMEWORK_RULES.each do |framework, rules|
      rules.fetch(:force, {}).each_key do |attribute|
        expect(allowed).to include(attribute),
          "#{framework} forces '#{attribute}', which EvidenceRequirement " \
          "does not accept."
      end
    end
  end

  it "keeps every shortened validity window inside the column constraint" do
    FRAMEWORK_RULES.each_value do |rules|
      cap = rules[:shorten_validity_to]
      next if cap.nil?

      expect(cap).to be_between(1, 3650)
    end
  end

  describe "SOC 2" do
    let(:rules) { FRAMEWORK_RULES.fetch("SOC2") }

    it "demands period coverage, because Type II tests operation over time" do
      expect(rules[:force]).to include(requires_period: true)
    end

    it "exempts artefacts for which a period is meaningless" do
      # A policy is in force or it is not; it does not cover a date range.
      # Forcing a period here would produce a finding nobody could ever clear.
      expect(rules[:except]).to include("approved_policy", "signed_agreement")
    end

    it "does not exempt the artefacts that carry its real findings" do
      # Change approvals and access removals are exactly what a Type II
      # assessor samples across the period.
      expect(rules[:except]).not_to include("ticket_export",
                                            "access_review_record",
                                            "log_sample")
    end
  end

  describe "exemptions" do
    # An exemption that leaves the explanatory note attached produces a
    # specification that contradicts itself: exempt from period coverage, and
    # told in the next line that it must cover a period. Caught in the seed
    # output rather than by a reader.
    it "never exempts an artefact from a rule it is not subject to" do
      FRAMEWORK_RULES.each do |framework, rules|
        next if rules.fetch(:except, []).empty?

        has_rule = rules.key?(:force) || rules.key?(:shorten_validity_to)
        expect(has_rule).to be(true),
          "#{framework} lists exemptions but forces nothing, so the " \
          "exemptions exempt from nothing."
      end
    end
  end

  it "describes what it asks of evidence wherever it departs from the default" do
    FRAMEWORK_RULES.each do |framework, rules|
      next if rules.empty?

      expect(rules[:note]).to be_present,
        "#{framework} changes the requirements but does not say why. " \
        "The note is shown to whoever has to collect the evidence."
    end
  end
end
