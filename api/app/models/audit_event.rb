require "digest"

# Append-only, and provably so.
#
# Refusing update and destroy in the model is a property of the application.
# Anyone with database access can still rewrite history with an UPDATE, and
# in a product whose entire value is that its record can be trusted, that is
# the gap that matters. "Our code does not allow edits" is a promise; a
# verifiable chain is evidence.
#
# Each event stores a digest over its own content plus the digest of the
# previous event in that tenant's chain. Changing any row — content, order,
# or by deleting one — breaks every digest from that point on, and #verify
# reports the sequence number where it first breaks.
#
# What this does and does not defend against, stated plainly: it detects
# tampering, it does not prevent it. An attacker who can write to the
# database can also recompute the whole chain. Defending against that needs
# the digests published somewhere the attacker does not control, which is out
# of scope here and noted in the README rather than pretended away.
class AuditEvent < ApplicationRecord
  include TenantScoped

  belongs_to :actor, class_name: "User", optional: true

  validates :action, :subject_type, :subject_id, presence: true

  before_validation { self.occurred_at ||= Time.current }
  before_update { raise ActiveRecord::ReadOnlyRecord, "audit events are append-only" }
  before_destroy { raise ActiveRecord::ReadOnlyRecord, "audit events are append-only" }

  scope :for_subject, ->(record) {
    where(subject_type: record.class.name, subject_id: record.id)
  }
  scope :in_order, -> { order(:sequence) }

  GENESIS = ("0" * 64).freeze

  def self.record!(action:, subject:, actor: Current.user, changeset: {})
    tenant_id = Current.tenant_id or
      raise TenantScoped::MissingTenantError, "no Current.tenant for audit event"

    # One row lock per tenant, so two concurrent writers cannot claim the
    # same predecessor and fork the chain. The lock is on the tenant row
    # rather than the table, so tenants do not block each other.
    transaction do
      seq = connection.select_value(sanitize_sql_array([
        "UPDATE tenants SET audit_sequence = audit_sequence + 1 " \
        "WHERE id = ? RETURNING audit_sequence", tenant_id
      ]))

      previous = where(sequence: seq - 1).pick(:row_hash) || GENESIS

      event = new(
        action:, subject_type: subject.class.name, subject_id: subject.id,
        actor:, changeset:, occurred_at: Time.current,
        sequence: seq, previous_hash: previous
      )
      event.row_hash = event.compute_hash
      event.save!
      event
    end
  end

  # The digest covers everything that would change the meaning of the event.
  # Keys are sorted so that two logically identical changesets always produce
  # the same digest regardless of insertion order, which matters because
  # jsonb does not preserve it.
  def compute_hash
    payload = {
      tenant_id:, sequence:, action:, subject_type:, subject_id:,
      actor_id:, occurred_at: occurred_at.utc.iso8601(6),
      changeset: canonical(changeset), previous_hash:
    }
    Digest::SHA256.hexdigest(canonical_json(payload))
  end

  def intact? = row_hash.present? && row_hash == compute_hash

  # Walks a tenant's chain and reports the first point where it breaks.
  #
  # Returns the sequence number and the reason rather than a bare false:
  # "your audit log has been altered" is alarming and useless, while "event
  # 412 does not match its own content" is a place to start looking.
  def self.verify(limit: nil)
    events = in_order
    events = events.limit(limit) if limit
    events = events.to_a

    expected_previous = GENESIS
    expected_sequence = 1

    events.each do |event|
      if event.sequence != expected_sequence
        return broken(event, :sequence_gap,
                      "expected sequence #{expected_sequence}, found #{event.sequence}; " \
                      "an event was deleted or inserted out of order")
      end
      if event.previous_hash != expected_previous
        return broken(event, :chain_break,
                      "does not point at the previous event's digest")
      end
      unless event.intact?
        return broken(event, :content_altered,
                      "its stored digest does not match its content")
      end

      expected_previous = event.row_hash
      expected_sequence += 1
    end

    { intact: true, events_checked: events.size,
      head: events.last&.row_hash }
  end

  def self.broken(event, reason, detail)
    { intact: false, reason: reason.to_s, broken_at_sequence: event.sequence,
      event_id: event.id, action: event.action, detail: }
  end
  private_class_method :broken

  private

  def canonical(value)
    case value
    when Hash then value.sort_by { |k, _| k.to_s }
                        .to_h { |k, v| [ k.to_s, canonical(v) ] }
    when Array then value.map { |v| canonical(v) }
    else value
    end
  end

  def canonical_json(value) = canonical(value).to_json
end
