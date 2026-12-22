require "net/http"
require "json"

module Collectors
  # Reads branch protection on a repository's default branch and turns it into
  # evidence for the change-management and secure-development controls.
  #
  # This is a real HTTP call against api.github.com. Without a token it raises
  # Unconfigured and the run is recorded as such — it does not fall back to a
  # stub that quietly reports success, because a collector that passes when it
  # cannot see anything is the exact failure this project is about.
  class GithubBranchProtection < Base
    API = "https://api.github.com"
    TIMEOUT = 10

    # Which controls this evidence speaks to, across frameworks.
    CONTROLS = %w[A.8.25 A.8.28 CC8.1 16.1].freeze

    def call
      require_config!(:owner, :repo)
      branch = config.fetch("branch", "main")

      protection = get("/repos/#{config['owner']}/#{config['repo']}/branches/#{branch}/protection")

      reviews = protection.dig("required_pull_request_reviews", "required_approving_review_count")
      checks = protection.dig("required_status_checks", "contexts") || []

      Outcome.new(
        status: :collected,
        records: CONTROLS.map do |code|
          {
            control_code: code,
            title: "Branch protection on #{config['owner']}/#{config['repo']}@#{branch}",
            kind: "log_export",
            valid_for_days: 7,
            detail: {
              required_reviewers: reviews,
              required_status_checks: checks,
              enforce_admins: protection.dig("enforce_admins", "enabled"),
              checked_at: Time.current.iso8601
            }
          }
        end
      )
    end

    private

    def get(path)
      uri = URI("#{API}#{path}")
      req = Net::HTTP::Get.new(uri)
      req["Authorization"] = "Bearer #{token}"
      req["Accept"] = "application/vnd.github+json"
      req["User-Agent"] = "baseline-grc"

      res = Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                            open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
        http.request(req)
      end

      case res
      when Net::HTTPSuccess then JSON.parse(res.body)
      when Net::HTTPUnauthorized, Net::HTTPForbidden
        # The single most common silent failure in this category. It is
        # surfaced as a distinct message so the fix is obvious.
        raise Unconfigured, "GitHub rejected the token (#{res.code})"
      when Net::HTTPNotFound
        raise "branch protection is not enabled, or the token cannot see it"
      else
        raise "GitHub returned #{res.code}"
      end
    end
  end

  # Same shape, different endpoint. Present to prove the interface holds for
  # more than one source.
  class GithubOrgSecurity < Base
    CONTROLS = %w[A.5.15 A.8.2 CC6.1].freeze

    def call
      require_config!(:org)
      _ = token
      raise "not implemented: org security settings collector is a stub"
    end
  end
end
