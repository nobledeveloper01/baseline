require "rails_helper"

# These examples are the differentiating behaviour of this product. Every
# platform in this category can tell you a control is implemented. The claim
# here is narrower and harder: that a control whose evidence comes from a
# source which has stopped reporting is NOT counted, and that the number
# visibly falls when that happens.
RSpec.describe "connector health and verifiability" do
  let(:tenant) { create(:tenant) }
  before { Current.tenant = tenant }
  after { Current.tenant = nil }

  let(:framework) { create(:framework) }
  let(:control) { create(:control, framework:) }
  let(:adoption) do
    create(:control_adoption, control:, status: "implemented")
  end

  describe "a connector that has stopped reporting" do
    let(:connector) do
      create(:connector, expected_interval_hours: 24,
                         last_success_at: 1.hour.ago)
    end
    let!(:evidence) do
      create(:evidence, control_adoption: adoption, source: "automated",
                        connector: connector, collected_on: Date.current,
                        expires_on: 1.year.from_now.to_date)
    end

    it "counts while the connector is reporting" do
      expect(connector.health).to eq(:healthy)
      expect(evidence.verification_state).to eq(:verified)
      expect(adoption.verifiable?).to be(true)
    end

    it "stops counting once the deadline passes, even though the evidence " \
       "itself has not expired" do
      later = 3.days.from_now

      # The evidence is still unexpired on its own terms.
      expect(evidence.expired?(as_of: later.to_date)).to be(false)
      expect(adoption.evidenced?(as_of: later.to_date)).to be(true)

      # But its source has gone quiet, so it proves nothing about that day.
      expect(connector.health(as_of: later)).to eq(:stale)
      expect(evidence.verification_state(as_of: later)).to eq(:unverifiable)
      expect(adoption.verifiable?(as_of: later)).to be(false)
      expect(adoption.unverifiable?(as_of: later)).to be(true)
    end

    it "makes the coverage number fall rather than hold steady" do
      before_json = Coverage.new([ adoption ]).as_json
      after_json = Coverage.new([ adoption ], as_of: 3.days.from_now).as_json

      expect(before_json[:verifiable_pct]).to eq(100.0)
      expect(after_json[:verifiable_pct]).to eq(0.0)

      # Implemented and evidenced are both unchanged. Only the third number
      # moved, which is the entire point of having a third number.
      expect(after_json[:implemented_pct]).to eq(100.0)
      expect(after_json[:evidenced_pct]).to eq(100.0)

      # And it names the connector responsible, not just the shortfall.
      expect(after_json[:unverifiable_controls].first[:reason])
        .to include(connector.name)
    end

    it "tolerates one missed cycle before declaring a source dead" do
      # 24-hour interval, grace of 2. A job 30 hours late is late; one 60
      # hours late has missed twice and is treated as broken.
      expect(connector.healthy?(as_of: connector.last_success_at + 30.hours))
        .to be(true)
      expect(connector.healthy?(as_of: connector.last_success_at + 60.hours))
        .to be(false)
    end
  end

  describe "manual evidence" do
    let!(:evidence) do
      create(:evidence, control_adoption: adoption, source: "manual",
                        collected_on: Date.current,
                        expires_on: 1.year.from_now.to_date)
    end

    it "does not depend on any connector" do
      # A signed policy document does not stop being itself because an API
      # token expired somewhere else.
      expect(evidence.verification_state(as_of: 5.years.from_now))
        .to eq(:expired)
      expect(evidence.verification_state).to eq(:verified)
      expect(adoption.verifiable?).to be(true)
    end
  end

  describe "a connector that has never run" do
    let(:connector) { create(:connector, last_success_at: nil) }

    it "is not healthy, rather than being given the benefit of the doubt" do
      expect(connector.health).to eq(:never_run)
      expect(connector.healthy?).to be(false)
    end
  end
end
