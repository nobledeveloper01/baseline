require "rails_helper"

RSpec.describe Licensing::Heartbeat do
  let(:pair) { Licensing::Key.generate_keypair }
  let(:installation) { Installation.current }

  before do
    allow(Licensing::Key).to receive(:public_key)
      .and_return(OpenSSL::PKey.read(pair.public_to_pem))
    allow(described_class).to receive(:endpoint).and_return("https://licences.example.test/check-in")
    installation.update!(licence_key: licence)
  end

  def licence
    Licensing::Key.issue(
      private_key: pair, id: "lic_1", customer: "Acme Ltd", plan: "standard",
      seats: 10, issued_at: 1.day.ago.iso8601, expires_at: 1.year.from_now.iso8601
    )
  end

  # The reply carries a signed verdict, so only we can revoke a licence.
  def verdict(revoked:, reason: nil, instance_id: installation.instance_id)
    Licensing::Key.issue(
      private_key: pair, id: "lic_1", customer: "Acme Ltd", plan: "standard",
      seats: 10, issued_at: Time.current.iso8601,
      expires_at: 1.year.from_now.iso8601,
      instance_id: instance_id, revoked: revoked, reason: reason
    )
  end

  # Stubbing the one HTTP call rather than adding an HTTP-stubbing gem for a
  # single outbound request.
  def replying(body, code: "200")
    response = instance_double(Net::HTTPOK, code: code, body: body)
    allow(response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(code == "200")
    allow_any_instance_of(described_class).to receive(:post).and_return(response)
  end

  it "records a successful check-in" do
    replying(JSON.generate(verdict: verdict(revoked: false)))
    expect(described_class.send!(installation)).to eq(:ok)
    expect(installation.reload.last_heartbeat_status).to eq("ok")
    expect(installation.last_heartbeat_at).to be_present
  end

  it "acts on a signed revocation" do
    replying(JSON.generate(verdict: verdict(revoked: true, reason: "Unpaid since March.")))
    expect(described_class.send!(installation)).to eq(:revoked)

    installation.reload
    expect(installation).to be_revoked
    expect(installation.revocation_reason).to eq("Unpaid since March.")
    expect(Licensing::Status.new(installation)).to be_restricted
  end

  it "lifts a revocation when the vendor says so" do
    installation.update!(revoked_at: Time.current, revocation_reason: "Unpaid.")
    replying(JSON.generate(verdict: verdict(revoked: false)))

    described_class.send!(installation)
    expect(installation.reload).not_to be_revoked
  end

  describe "replies it must not act on" do
    # Without this, anyone who could answer DNS on the customer's network
    # could switch off their compliance tool.
    it "ignores an unsigned revocation" do
      replying(JSON.generate(revoked: true, reason: "Turn yourself off."))
      expect(described_class.send!(installation)).to eq(:unverified)
      expect(installation.reload).not_to be_revoked
    end

    it "ignores a revocation signed by somebody else" do
      other = Licensing::Key.issue(
        private_key: Licensing::Key.generate_keypair, id: "lic_1",
        customer: "Acme", plan: "standard", seats: 10,
        issued_at: Time.current.iso8601, expires_at: 1.year.from_now.iso8601,
        instance_id: installation.instance_id, revoked: true
      )
      replying(JSON.generate(verdict: other))

      expect(described_class.send!(installation)).to eq(:unverified)
      expect(installation.reload).not_to be_revoked
    end

    # A genuine, signed revocation meant for a different customer must not
    # work when replayed against this one.
    it "ignores a signed revocation addressed to another installation" do
      replying(JSON.generate(verdict: verdict(revoked: true, instance_id: SecureRandom.uuid)))
      expect(described_class.send!(installation)).to eq(:unverified)
      expect(installation.reload).not_to be_revoked
    end

    it "ignores a reply that is not readable" do
      replying("<html>502 Bad Gateway</html>")
      expect(described_class.send!(installation)).to eq(:unverified)
      expect(installation.reload).not_to be_revoked
    end
  end

  describe "when we cannot be reached" do
    # The rule that matters commercially: our outage is not their outage.
    it "leaves the installation working and records that we went quiet" do
      allow_any_instance_of(described_class).to receive(:post).and_raise(Errno::ECONNREFUSED)

      expect(described_class.send!(installation)).to eq(:unreachable)
      expect(installation.reload).not_to be_revoked
      expect(Licensing::Status.new(installation)).not_to be_restricted
      expect(installation.last_heartbeat_status).to eq("unreachable")
    end

    it "survives a timeout the same way" do
      allow_any_instance_of(described_class).to receive(:post).and_raise(Net::ReadTimeout)
      expect(described_class.send!(installation)).to eq(:unreachable)
      expect(Licensing::Status.new(installation.reload)).not_to be_restricted
    end

    it "treats a server error as unreachable rather than as a verdict" do
      replying("", code: "500")
      expect(described_class.send!(installation)).to eq(:unreachable)
      expect(installation.reload).not_to be_revoked
    end
  end

  describe "what it sends" do
    # The answer to "what does this send home" has to be short enough to say
    # out loud to a security-conscious buyer.
    it "sends counts and identifiers, and nothing about people or evidence" do
      tenant = create(:tenant, name: "Northwind Health")
      create(:user, tenant: tenant, name: "Ada Admin", email: "ada@northwind.test")

      body = described_class.new(installation).send(:payload)

      expect(body.keys).to match_array(
        %i[licence_id instance_id version seats_used tenants checked_in_at]
      )
      expect(JSON.generate(body)).not_to include("Ada", "ada@northwind.test", "Northwind")
    end
  end
end
