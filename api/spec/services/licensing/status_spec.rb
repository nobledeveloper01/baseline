require "rails_helper"

RSpec.describe Licensing::Status do
  let(:pair) { Licensing::Key.generate_keypair }
  let(:installation) { Installation.current }

  before do
    # The installation verifies against the key the application ships with,
    # so the test keypair has to stand in for it.
    allow(Licensing::Key).to receive(:public_key)
      .and_return(OpenSSL::PKey.read(pair.public_to_pem))
  end

  def licence(**overrides)
    Licensing::Key.issue(
      private_key: pair, id: "lic_1", customer: "Acme Ltd", plan: "standard",
      seats: 10, issued_at: 1.day.ago.iso8601,
      expires_at: 1.year.from_now.iso8601, **overrides
    )
  end

  def install(key) = installation.tap { |i| i.update!(licence_key: key) }

  describe "with no licence" do
    it "restricts, and says what is missing" do
      status = described_class.new(installation)
      expect(status.state).to eq(:restricted)
      expect(status.reason).to match(/no licence key/i)
    end
  end

  describe "with a good licence" do
    it "is ok, and reports who it is for" do
      status = described_class.new(install(licence))
      expect(status.state).to eq(:ok)
      expect(status.customer).to eq("Acme Ltd")
      expect(status.seats).to eq(10)
    end

    it "ignores a key that does not verify, rather than trusting its claims" do
      install("BLN1.rubbish.rubbish")
      expect(described_class.new(installation).state).to eq(:restricted)
    end
  end

  describe "expiry" do
    it "warns ahead of time so a renewal can be arranged" do
      status = described_class.new(install(licence(expires_at: 10.days.from_now.iso8601)))
      expect(status.state).to eq(:warning)
      expect(status.reason).to match(/expires in 10 days/)
    end

    # A licence should not fail on a midnight boundary while a renewal is in
    # somebody's accounts-payable queue.
    it "keeps working through the grace period after expiry" do
      status = described_class.new(install(licence(expires_at: 1.day.ago.iso8601)))
      expect(status.state).to eq(:warning)
      expect(status).not_to be_restricted
    end

    it "restricts once the grace period is over" do
      status = described_class.new(install(licence(expires_at: 10.days.ago.iso8601)))
      expect(status.state).to eq(:restricted)
      expect(status.reason).to match(/readable and exportable/)
    end
  end

  describe "seats" do
    it "counts people who can sign in, across every tenant" do
      a = create(:tenant)
      b = create(:tenant)
      create(:user, tenant: a)
      create(:user, tenant: b)
      create(:user, tenant: b, deactivated_at: Time.current)

      expect(described_class.new(install(licence)).seats_used).to eq(2)
    end

    it "restricts when more people have access than the licence covers" do
      tenant = create(:tenant)
      3.times { create(:user, tenant: tenant) }

      status = described_class.new(install(licence(seats: 2)))
      expect(status.state).to eq(:restricted)
      expect(status.reason).to match(/covers 2 people, and 3 have access/)
    end

    # Revoking access has to be the way out of the seat limit, or the
    # restriction would have no remedy inside the application.
    it "clears once somebody's access is revoked" do
      tenant = create(:tenant)
      users = Array.new(3) { create(:user, tenant: tenant) }
      install(licence(seats: 2))
      expect(described_class.new(installation)).to be_restricted

      User.unscoped_across_tenants { users.last.update!(deactivated_at: Time.current) }
      expect(described_class.new(installation.reload)).not_to be_restricted
    end
  end

  describe "revocation" do
    it "restricts, and repeats the reason given" do
      install(licence)
      installation.update!(revoked_at: Time.current,
                           revocation_reason: "Subscription cancelled.")

      status = described_class.new(installation)
      expect(status.state).to eq(:restricted)
      expect(status.reason).to include("Subscription cancelled.")
    end
  end
end
