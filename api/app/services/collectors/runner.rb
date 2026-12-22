module Collectors
  # Executes one connector and records what happened, whichever way it went.
  #
  # `last_success_at` only moves on an actual success. That single rule is
  # what makes a dead connector visible: evidence it produced stays attached
  # and unexpired, but stops counting as verifiable once the deadline passes,
  # so the coverage number falls on its own without anybody noticing first.
  class Runner
    def initialize(connector, as_of: Time.current)
      @connector = connector
      @as_of = as_of
    end

    def call
      run = CollectionRun.create!(
        connector: @connector, tenant: @connector.tenant,
        status: "running", started_at: @as_of
      )

      begin
        outcome = Base.for(@connector).call
        persist(outcome.records)
        succeed(run, outcome.records.size)
      rescue Base::Unconfigured => e
        # Distinguished from a failure on purpose. "Nobody gave us a token"
        # and "the API is down" need different humans to act.
        finish(run, "unconfigured", e)
      rescue StandardError => e
        finish(run, "failed", e)
      end

      run
    end

    private

    def succeed(run, count)
      @connector.update!(last_success_at: @as_of, last_attempt_at: @as_of,
                         last_error: nil)
      run.update!(status: "succeeded", finished_at: Time.current,
                  evidence_touched: count)
      AuditEvent.record!(action: "connector.collected", subject: @connector,
                         actor: nil,
                         changeset: { records: count, connector: @connector.name })
    end

    def finish(run, status, error)
      # Deliberately does not touch last_success_at.
      @connector.update!(last_attempt_at: @as_of,
                         last_error: "#{error.class}: #{error.message}".first(250))
      run.update!(status: status, finished_at: Time.current,
                  error_class: error.class.name,
                  error_message: error.message.first(1000))
      AuditEvent.record!(
        action: "connector.#{status}", subject: @connector, actor: nil,
        changeset: { connector: @connector.name, error: error.message.first(250) }
      )
    end

    def persist(records)
      records.each do |rec|
        control = Control.find_by(code: rec[:control_code])
        next if control.nil?

        adoption = ControlAdoption.find_by(control_id: control.id)
        next if adoption.nil?

        evidence = Evidence.find_or_initialize_by(
          control_adoption: adoption, connector: @connector,
          title: rec[:title]
        )
        evidence.assign_attributes(
          tenant: @connector.tenant, source: "automated", kind: rec[:kind],
          collected_on: @as_of.to_date,
          expires_on: @as_of.to_date + rec.fetch(:valid_for_days, 7),
          last_verified_at: @as_of,
          checksum: Digest::SHA256.hexdigest(rec[:detail].to_json).first(32)
        )
        evidence.save!
      end
    end
  end
end
