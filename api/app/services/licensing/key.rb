require "openssl"
require "base64"
require "json"

module Licensing
  # A licence key: a signed statement about who may run this installation.
  #
  # The key carries its own claims — customer, seats, expiry — and an Ed25519
  # signature over them. Verification needs only the public key, which ships
  # with the application, so an installation can check its own licence with no
  # network and no secrets of ours on the customer's server.
  #
  # Editing any claim invalidates the signature, and producing a new signature
  # needs the private key, which never leaves us. What this does NOT defend
  # against is someone deleting the verification code: this is Ruby source on
  # their own server. Licensing makes overuse deliberate rather than
  # accidental; it is not a technical barrier against a determined customer,
  # and the contract is what actually binds them. Said plainly here so nobody
  # mistakes it for DRM.
  class Key
    class Invalid < StandardError; end

    PREFIX = "BLN1"
    # Claims every key must carry. A key missing one is malformed rather than
    # merely unlucky, and is refused before any date arithmetic happens.
    REQUIRED = %w[id customer plan seats issued_at expires_at].freeze

    class << self
      # Produces a key. Ours alone: it needs the private half.
      def issue(private_key:, **claims)
        claims = claims.transform_keys(&:to_s)
        missing = REQUIRED - claims.keys
        raise Invalid, "missing claims: #{missing.join(', ')}" if missing.any?

        payload = encode(JSON.generate(claims))
        signature = encode(private_key.sign(nil, payload))
        "#{PREFIX}.#{payload}.#{signature}"
      end

      # Returns the claims, or raises Invalid. Does not consider expiry:
      # an expired licence is genuine, and the difference matters to the
      # person reading the screen.
      def verify(key, public_key: self.public_key)
        prefix, payload, signature = key.to_s.strip.split(".")
        raise Invalid, "not a Baseline licence key" unless prefix == PREFIX
        raise Invalid, "the key is incomplete" if payload.blank? || signature.blank?

        unless public_key.verify(nil, decode(signature), payload)
          raise Invalid, "the signature does not match the key's contents"
        end

        JSON.parse(decode(payload))
      rescue ArgumentError, JSON::ParserError, OpenSSL::PKey::PKeyError
        # A key mangled in transit — truncated by an email client, or with a
        # character dropped — lands here rather than as a 500.
        raise Invalid, "the key is damaged or incomplete"
      end

      def public_key
        @public_key ||= OpenSSL::PKey.read(public_key_pem)
      end

      def public_key_pem
        ENV["BASELINE_LICENCE_PUBLIC_KEY"].presence || Rails.root.join(PUBLIC_KEY_PATH).read
      end

      def generate_keypair = OpenSSL::PKey.generate_key("ED25519")

      private

      # URL-safe and unpadded, so a key survives being pasted into a form, a
      # YAML file or a shell variable without quoting.
      def encode(bytes) = Base64.urlsafe_encode64(bytes, padding: false)
      def decode(text) = Base64.urlsafe_decode64(text)
    end

    PUBLIC_KEY_PATH = "config/licence_public_key.pem".freeze
  end
end
