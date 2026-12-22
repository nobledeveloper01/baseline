require "rails_helper"

# This file is the feature. Anything can claim an append-only log; these
# examples go behind the application's back with raw SQL — exactly what an
# insider with database access would do — and assert the chain notices.
RSpec.describe "the audit chain" do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, tenant:) }
  before { Current.tenant = tenant }
  after { Current.tenant = nil }

  def write(n = 3)
    (1..n).map do |i|
      AuditEvent.record!(action: "risk.updated", subject: tenant, actor: user,
                         changeset: { step: i })
    end
  end

  it "links each event to the one before it" do
    events = write(3)

    expect(events.first.previous_hash).to eq(AuditEvent::GENESIS)
    expect(events.second.previous_hash).to eq(events.first.row_hash)
    expect(events.third.previous_hash).to eq(events.second.row_hash)
    expect(events.map(&:sequence)).to eq([ 1, 2, 3 ])
  end

  it "verifies an untouched chain" do
    write(5)
    expect(AuditEvent.verify).to include(intact: true, events_checked: 5)
  end

  it "catches an event whose content was edited directly in SQL" do
    events = write(4)
    target = events.third

    # The application refuses this. The database does not.
    ActiveRecord::Base.connection.execute(
      "UPDATE audit_events SET action = 'risk.viewed' WHERE id = #{target.id}"
    )
    expect(AuditEvent.find(target.id).action).to eq("risk.viewed")

    result = AuditEvent.verify
    expect(result[:intact]).to be(false)
    expect(result[:reason]).to eq("content_altered")
    expect(result[:broken_at_sequence]).to eq(3)
  end

  it "catches a changeset edited in place" do
    events = write(3)
    ActiveRecord::Base.connection.execute(
      "UPDATE audit_events SET changeset = '{\"step\": 99}' " \
      "WHERE id = #{events.second.id}"
    )

    expect(AuditEvent.verify).to include(intact: false,
                                         reason: "content_altered",
                                         broken_at_sequence: 2)
  end

  it "catches a deleted event" do
    events = write(4)
    ActiveRecord::Base.connection.execute(
      "DELETE FROM audit_events WHERE id = #{events.second.id}"
    )

    # Removing an event leaves a hole in the sequence, which is detected
    # before any digest is even recomputed.
    result = AuditEvent.verify
    expect(result[:intact]).to be(false)
    expect(result[:reason]).to eq("sequence_gap")
    expect(result[:broken_at_sequence]).to eq(3)
  end

  it "catches an event forged with a plausible digest" do
    write(2)

    # An attacker who inserts a row but cannot recompute the chain.
    ActiveRecord::Base.connection.execute(<<~SQL)
      INSERT INTO audit_events
        (tenant_id, action, subject_type, subject_id, changeset, occurred_at,
         sequence, row_hash, previous_hash)
      VALUES
        (#{tenant.id}, 'risk.approved', 'Tenant', #{tenant.id}, '{}', NOW(),
         3, '#{'a' * 64}', '#{'b' * 64}')
    SQL

    expect(AuditEvent.verify).to include(intact: false, reason: "chain_break",
                                         broken_at_sequence: 3)
  end

  it "keeps each tenant on its own chain" do
    other = create(:tenant)
    write(3)

    Current.tenant = other
    theirs = AuditEvent.record!(action: "risk.created", subject: other)

    # A second tenant's first event starts from genesis, not from somebody
    # else's third event. Otherwise one tenant's activity would be inferable
    # from another's chain.
    expect(theirs.sequence).to eq(1)
    expect(theirs.previous_hash).to eq(AuditEvent::GENESIS)
    expect(AuditEvent.verify).to include(intact: true, events_checked: 1)
  end

  it "still refuses edits through the application" do
    event = write(1).first
    expect { event.update!(action: "tampered") }
      .to raise_error(ActiveRecord::ReadOnlyRecord)
    expect { event.destroy! }
      .to raise_error(ActiveRecord::ReadOnlyRecord)
  end
end
