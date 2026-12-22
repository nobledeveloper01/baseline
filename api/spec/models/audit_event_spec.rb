require "rails_helper"

RSpec.describe AuditEvent do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, tenant: tenant) }

  before { Current.user = user }

  it "records an action against a subject" do
    risk = create(:risk)
    event = described_class.record!(action: "risk.created", subject: risk)

    expect(event).to have_attributes(
      action: "risk.created", subject_type: "Risk", subject_id: risk.id,
      actor: user, tenant: tenant
    )
    expect(event.occurred_at).to be_present
  end

  # An audit trail the audited party can edit is not an audit trail.
  describe "append-only enforcement" do
    let(:event) { described_class.record!(action: "x", subject: create(:risk)) }

    it "refuses to be updated" do
      expect { event.update!(action: "y") }
        .to raise_error(ActiveRecord::ReadOnlyRecord, /append-only/)
    end

    it "refuses to be destroyed" do
      expect { event.destroy! }
        .to raise_error(ActiveRecord::ReadOnlyRecord, /append-only/)
    end

    it "survives destruction of its subject" do
      risk = create(:risk)
      described_class.record!(action: "risk.created", subject: risk)
      risk.destroy!

      expect(described_class.where(subject_id: risk.id, subject_type: "Risk"))
        .to exist
    end
  end

  it "finds the trail for a given record" do
    risk = create(:risk)
    other = create(:risk)
    described_class.record!(action: "risk.created", subject: risk)
    described_class.record!(action: "risk.updated", subject: risk)
    described_class.record!(action: "risk.created", subject: other)

    expect(described_class.for_subject(risk).pluck(:action))
      .to contain_exactly("risk.created", "risk.updated")
  end
end
