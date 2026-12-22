require "rails_helper"

RSpec.describe Licensing::Key do
  let(:pair) { described_class.generate_keypair }
  let(:public_key) { OpenSSL::PKey.read(pair.public_to_pem) }

  def issue(**overrides)
    described_class.issue(
      private_key: pair,
      id: "lic_test", customer: "Acme Ltd", plan: "standard", seats: 10,
      issued_at: Time.current.iso8601,
      expires_at: 1.year.from_now.iso8601, **overrides
    )
  end

  it "round-trips the claims it was given" do
    claims = described_class.verify(issue, public_key: public_key)
    expect(claims).to include("customer" => "Acme Ltd", "seats" => 10)
  end

  it "refuses a key with a claim missing" do
    expect { described_class.issue(private_key: pair, customer: "Acme Ltd") }
      .to raise_error(described_class::Invalid, /missing claims/)
  end

  # The whole point: the claims cannot be edited without the private key.
  it "refuses a key whose claims were edited" do
    prefix, payload, signature = issue.split(".")
    claims = JSON.parse(Base64.urlsafe_decode64(payload))
    claims["seats"] = 10_000
    forged = [ prefix, Base64.urlsafe_encode64(JSON.generate(claims), padding: false),
               signature ].join(".")

    expect { described_class.verify(forged, public_key: public_key) }
      .to raise_error(described_class::Invalid, /signature/)
  end

  it "refuses a key signed by somebody else's private key" do
    other = described_class.issue(
      private_key: described_class.generate_keypair,
      id: "lic_forged", customer: "Acme Ltd", plan: "standard", seats: 10,
      issued_at: Time.current.iso8601, expires_at: 1.year.from_now.iso8601
    )

    expect { described_class.verify(other, public_key: public_key) }
      .to raise_error(described_class::Invalid, /signature/)
  end

  # Keys get pasted into forms and emailed. Damage should read as damage.
  it "refuses a truncated key without raising something unhelpful" do
    expect { described_class.verify(issue[0..-5], public_key: public_key) }
      .to raise_error(described_class::Invalid)
  end

  it "refuses text that is not a key at all" do
    [ "", "hello", "BLN1.", "BLN1.a.b", "XXXX.a.b" ].each do |rubbish|
      expect { described_class.verify(rubbish, public_key: public_key) }
        .to raise_error(described_class::Invalid), "accepted #{rubbish.inspect}"
    end
  end

  it "verifies an expired key, leaving expiry to be judged separately" do
    claims = described_class.verify(issue(expires_at: 1.day.ago.iso8601),
                                    public_key: public_key)
    expect(Time.zone.parse(claims["expires_at"])).to be < Time.current
  end

  it "ships a public key with the application" do
    expect(described_class.public_key).to be_a(OpenSSL::PKey::PKey)
  end
end
