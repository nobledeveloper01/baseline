require "net/http"

module Licensing
  # The daily check-in.
  #
  # Sends: which licence, which installation, which version, how many seats
  # are in use. Deliberately nothing else — no tenant names, no user names,
  # no email addresses, no evidence. A compliance tool that quietly shipped
  # its customers' data home would deserve to lose the sale, and the first
  # thing a security-conscious buyer will ask is exactly what this sends.
  # The answer has to be short enough to say out loud.
  #
  # Receives: whether the licence still stands. A revocation is acted on only
  # when it is signed by the same key that signs licences. Without that,
  # anyone able to answer DNS on the customer's network could switch off
  # their compliance tool, and an outage could do it by accident.
  #
  # Cannot reach us? Nothing happens. The installation keeps working on the
  # licence it already holds, which is signed and carries its own expiry.
  # Bricking a paying customer because our server was down would be a
  # self-inflicted incident on their side of the fence.
  class Heartbeat
    TIMEOUT = 10

    def self.endpoint = ENV["BASELINE_LICENCE_HOME"].presence

    def self.send!(installation = Installation.current)
      new(installation).call
    end

    def initialize(installation)
      @installation = installation
    end

    def call
      return record(:skipped, "No check-in address is configured.") if self.class.endpoint.blank?
      return record(:skipped, "No licence key to check in with.") if @installation.licence_key.blank?

      response = post
      handle(response)
    rescue StandardError => e
      # Timeouts, DNS failures, TLS errors, malformed replies. Recorded so an
      # administrator can see we have not been heard from, and otherwise
      # ignored.
      record(:unreachable, e.class.name)
    end

    private

    def payload
      status = Status.new(@installation)
      {
        licence_id: status.licence_id,
        instance_id: @installation.instance_id,
        version: Baseline::VERSION,
        seats_used: status.seats_used,
        tenants: Tenant.count,
        checked_in_at: Time.current.iso8601
      }
    end

    def post
      uri = URI.parse(self.class.endpoint)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = http.read_timeout = TIMEOUT

      request = Net::HTTP::Post.new(uri.path.presence || "/",
                                    "Content-Type" => "application/json")
      request.body = JSON.generate(payload)
      http.request(request)
    end

    def handle(response)
      return record(:unreachable, "HTTP #{response.code}") unless response.is_a?(Net::HTTPSuccess)

      body = JSON.parse(response.body.to_s)
      verdict = signed_verdict(body)
      return record(:unverified, "The reply was not signed by us.") if verdict.nil?

      apply(verdict)
    rescue JSON::ParserError
      record(:unverified, "The reply was not readable.")
    end

    # The reply must itself be a signed statement about this installation.
    # Checking the instance id inside the signed part stops a signed "revoked"
    # meant for one customer being replayed against another.
    def signed_verdict(body)
      claims = Key.verify(body["verdict"].to_s)
      return nil unless claims["instance_id"] == @installation.instance_id

      claims
    rescue Key::Invalid
      nil
    end

    def apply(verdict)
      if verdict["revoked"]
        @installation.update!(revoked_at: Time.current,
                              revocation_reason: verdict["reason"].presence)
        record(:revoked, verdict["reason"].presence || "Withdrawn by the vendor.")
      else
        @installation.update!(revoked_at: nil, revocation_reason: nil)
        record(:ok, nil)
      end
    end

    def record(status, detail)
      @installation.update!(last_heartbeat_at: Time.current,
                            last_heartbeat_status: status.to_s,
                            last_heartbeat_detail: detail)
      status
    end
  end
end
