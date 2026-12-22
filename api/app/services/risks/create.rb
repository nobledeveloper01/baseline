module Risks
  # Creating a risk also writes an audit event and, when control ids are
  # supplied, links them. All three must land together or not at all, which is
  # why this is a service object rather than a fat controller action.
  class Create
    Result = Struct.new(:risk, :errors, keyword_init: true) do
      def success? = errors.blank?
    end

    MAX_REFERENCE_ATTEMPTS = 3

    def initialize(attributes:, control_adoption_ids: [], actor: Current.user)
      @attributes = attributes
      @control_adoption_ids = Array(control_adoption_ids)
      @actor = actor
    end

    def call
      attempts = 0
      begin
        attempts += 1
        risk = build_and_save
        Result.new(risk:, errors: nil)
      rescue ActiveRecord::RecordNotUnique => e
        # Postgres rejected it at the index. Clear the reference so it is
        # derived again, and retry.
        raise if attempts >= MAX_REFERENCE_ATTEMPTS || !e.message.include?("reference")

        @attributes = attributes.except(:reference, "reference")
        retry
      rescue ActiveRecord::RecordInvalid => e
        # A reference clash usually surfaces here rather than as
        # RecordNotUnique, because the uniqueness validation runs its SELECT
        # first. It is still a clash, not bad user input, so it retries: the
        # caller asked for a risk, not for a particular number.
        if reference_clash?(e.record) && attempts < MAX_REFERENCE_ATTEMPTS
          @attributes = attributes.except(:reference, "reference")
          retry
        end

        Result.new(risk: e.record, errors: e.record.errors)
      end
    end

    private

    attr_reader :attributes, :control_adoption_ids, :actor

    def reference_clash?(record)
      record.errors.added?(:reference, :taken) ||
        record.errors[:reference].any? { |m| m.include?("already been taken") }
    end

    def build_and_save
      ActiveRecord::Base.transaction do
        risk = Risk.new(attributes)
        risk.owner ||= actor
        risk.save!

        link_controls(risk)
        AuditEvent.record!(
          action: "risk.created", subject: risk, actor:,
          changeset: risk.attributes.slice(
            "reference", "title", "inherent_likelihood", "inherent_impact"
          )
        )
        risk
      end
    end

    def link_controls(risk)
      return if control_adoption_ids.empty?

      # Loaded through the tenant-scoped relation, so ids belonging to another
      # tenant simply do not resolve and the mismatch surfaces here rather
      # than creating a cross-tenant link.
      found = ControlAdoption.where(id: control_adoption_ids)
      missing = control_adoption_ids.map(&:to_i) - found.map(&:id)
      if missing.any?
        risk.errors.add(:control_adoption_ids, "not found: #{missing.join(', ')}")
        raise ActiveRecord::RecordInvalid, risk
      end

      found.each { |a| risk.risk_controls.create!(control_adoption: a) }
    end
  end
end
