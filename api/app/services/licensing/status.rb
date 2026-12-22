module Licensing
  # What the licence currently permits, and why.
  #
  # Returns one of three states:
  #   :ok         — everything works
  #   :warning    — everything works, and something needs attention soon
  #   :restricted — the record stays readable and exportable; nothing can
  #                 be changed until the licence is put right
  #
  # Restricted never means "locked out". This is a compliance record: taking
  # it away from a customer could land in the middle of a real audit, and a
  # billing dispute should not become their emergency. They keep everything
  # they have put in; they cannot carry on working until they renew.
  class Status
    # How long before expiry to start saying so. Long enough for a renewal
    # to go through a finance department, which is the actual constraint.
    WARN_WITHIN = 30.days

    # A licence is not failed the moment a clock ticks over midnight in a
    # timezone nobody agreed on. The grace period also covers the gap
    # between a renewal being paid and the new key being pasted in.
    GRACE = 3.days

    attr_reader :state, :reason, :claims, :installation

    def initialize(installation = Installation.current)
      @installation = installation
      @claims = installation.licence_claims
      @state, @reason = evaluate
    end

    def restricted? = state == :restricted
    def ok? = state == :ok

    def expires_at = claims && Time.zone.parse(claims["expires_at"].to_s)
    def seats = claims && claims["seats"].to_i
    def customer = claims && claims["customer"]
    def plan = claims && claims["plan"]
    def licence_id = claims && claims["id"]

    # Active users across every tenant in this installation. A seat is a
    # person who can sign in, so deactivated accounts do not count: that is
    # also what makes "revoke someone to free a seat" work as expected.
    def seats_used
      User.unscoped_across_tenants { User.where(deactivated_at: nil).count }
    end

    def over_seats? = seats.present? && seats.positive? && seats_used > seats

    def as_json(*)
      {
        state: state, reason: reason, customer: customer, plan: plan,
        licence_id: licence_id, expires_at: expires_at,
        seats: seats, seats_used: seats_used, over_seats: over_seats?,
        instance_id: installation.instance_id,
        last_heartbeat_at: installation.last_heartbeat_at,
        last_heartbeat_status: installation.last_heartbeat_status,
        last_heartbeat_detail: installation.last_heartbeat_detail
      }
    end

    private

    def evaluate
      return [ :restricted, "This installation has no licence key yet." ] if claims.nil?

      if installation.revoked?
        return [ :restricted, revocation_message ]
      end

      expired_state || seat_state || expiring_soon_state || [ :ok, nil ]
    end

    def revocation_message
      detail = installation.revocation_reason.presence
      base = "This licence has been withdrawn."
      detail ? "#{base} #{detail}" : base
    end

    def expired_state
      return nil if expires_at.nil? || expires_at > Time.current

      if Time.current <= expires_at + GRACE
        [ :warning,
          "This licence expired on #{expires_at.to_date.to_fs(:long)}. It keeps " \
          "working for a few days so a renewal has time to arrive." ]
      else
        [ :restricted,
          "This licence expired on #{expires_at.to_date.to_fs(:long)}. The record " \
          "stays readable and exportable, but nothing can be changed until it is renewed." ]
      end
    end

    # Over the seat count restricts rather than warns, because the alternative
    # is a licence that silently means nothing once ignored for long enough.
    def seat_state
      return nil unless over_seats?

      [ :restricted,
        "This licence covers #{seats} #{'person'.pluralize(seats)}, and " \
        "#{seats_used} have access. Revoke access for #{seats_used - seats} of " \
        "them, or raise the licence, before making further changes." ]
    end

    def expiring_soon_state
      return nil if expires_at.nil? || expires_at > WARN_WITHIN.from_now

      days = ((expires_at - Time.current) / 1.day).ceil
      [ :warning,
        "This licence expires in #{days} #{'day'.pluralize(days)}, on " \
        "#{expires_at.to_date.to_fs(:long)}." ]
    end
  end
end
