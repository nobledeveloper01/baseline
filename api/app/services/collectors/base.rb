module Collectors
  # A collector turns an external system's state into evidence.
  #
  # Three outcomes, and the difference between them is the whole point:
  #
  #   collected     we looked, and here is what we found
  #   unconfigured  we cannot look, because we were never given credentials
  #   failed        we tried to look and could not
  #
  # Only the first produces evidence. The other two must never leave previous
  # evidence looking current, which is why the runner records them as runs
  # that did not succeed rather than skipping them silently.
  class Base
    Outcome = Struct.new(:status, :records, :error, keyword_init: true) do
      def succeeded? = status == :collected
    end

    class Unconfigured < StandardError; end

    def initialize(connector)
      @connector = connector
    end

    attr_reader :connector

    def call
      raise NotImplementedError, "#{self.class} must implement #call"
    end

    # Each record is { control_code:, title:, kind:, detail:, valid_for_days: }
    def self.for(connector)
      case connector.kind
      when "github_branch_protection" then GithubBranchProtection.new(connector)
      when "github_org_security" then GithubOrgSecurity.new(connector)
      else raise ArgumentError, "no collector for #{connector.kind}"
      end
    end

    private

    def config = connector.config

    def require_config!(*keys)
      missing = keys.reject { |k| config[k.to_s].present? }
      return if missing.empty?

      raise Unconfigured, "missing configuration: #{missing.join(', ')}"
    end

    # Credentials are read from the environment, never stored in the config
    # column. A token in a database row is a token in every backup, every
    # replica and every screenshot of that row.
    def token
      value = ENV[config.fetch("token_env", "")].presence
      raise Unconfigured, "no token in #{config['token_env'] || 'ENV'}" if value.nil?

      value
    end
  end
end
