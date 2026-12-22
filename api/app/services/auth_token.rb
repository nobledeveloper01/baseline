# Signed, short-lived bearer tokens.
#
# The secret comes from Rails credentials, not from a literal, and the token
# carries only a user id and an expiry. It deliberately does not carry the
# tenant id: a token that asserts its own tenant lets a tampered-with payload
# choose which tenant to read, so the tenant is always looked up from the user
# record on each request.
class AuthToken
  ALGORITHM = "HS256"
  TTL = 12.hours

  class InvalidToken < StandardError; end

  class << self
    def issue(user, now: Time.current)
      JWT.encode(
        { sub: user.id, iat: now.to_i, exp: (now + TTL).to_i },
        secret, ALGORITHM
      )
    end

    def user_from(token)
      payload, = JWT.decode(token, secret, true, algorithm: ALGORITHM)
      # The token's subject IS the identity, and it determines which tenant
      # the request then runs as, so this one lookup has to precede the fence.
      #
      # Deactivated users are refused here rather than at sign-in alone.
      # Withdrawing access has to end the sessions already running, or
      # "revoke" means nothing until the token happens to expire: the person
      # keeps reading the compliance record for the rest of the token's life.
      user = User.unscoped_across_tenants { User.find_by(id: payload["sub"]) }
      return nil if user.nil? || user.deactivated_at.present?

      user
    rescue JWT::DecodeError, JWT::ExpiredSignature => e
      raise InvalidToken, e.message
    end

    private

    def secret
      Rails.application.secret_key_base
    end
  end
end
