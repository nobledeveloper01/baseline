require "rails_helper"

RSpec.describe Users::Administration do
  let(:tenant) { Tenant.create!(name: "Acme", slug: "acme") }

  # Built before Current.user is set, so creation crosses the fence the same
  # way the factory does.
  def make(name, email, role)
    User.unscoped_across_tenants do
      User.create!(tenant: tenant, name: name, email: email,
                   password: "demo-password", role: role)
    end
  end
  let(:admin) { make("Ada", "ada@acme.test", "admin") }
  let(:other_admin) { make("Bo", "bo@acme.test", "admin") }
  let(:contributor) { make("Cy", "cy@acme.test", "contributor") }

  subject(:administration) { described_class.new(admin) }

  # A `before` hook, not `around`: rails_helper registers a global
  # `config.before { Current.reset }`, which runs inside any `around` here and
  # would wipe the identity before the example body ran.
  before { Current.user = admin }
  after { Current.reset }

  describe "protecting the last administrator" do
    it "refuses to deactivate the only active admin" do
      contributor # a non-admin does not count
      expect { administration.deactivate!(admin) }
        .to raise_error(described_class::Refused, /your own account/)
    end

    it "refuses to demote the only active admin" do
      actor = described_class.new(contributor)
      expect { actor.change_role!(admin, "contributor") }
        .to raise_error(described_class::Refused, /only active administrator/)
    end

    it "allows demotion once a second admin exists" do
      other_admin
      actor = described_class.new(contributor)
      expect { actor.change_role!(admin, "contributor") }.not_to raise_error
      expect(admin.reload.role).to eq("contributor")
    end

    # A deactivated admin is not an admin for this purpose. Counting them
    # would let the last *usable* admin be removed.
    it "does not count a deactivated admin as cover" do
      other_admin.update!(deactivated_at: Time.current)
      actor = described_class.new(contributor)
      expect { actor.change_role!(admin, "contributor") }
        .to raise_error(described_class::Refused, /only active administrator/)
    end
  end

  describe "self-protection" do
    it "refuses to change your own role" do
      expect { administration.change_role!(admin, "auditor") }
        .to raise_error(described_class::Refused, /your own role/)
    end

    it "refuses to deactivate yourself" do
      expect { administration.deactivate!(admin) }
        .to raise_error(described_class::Refused, /your own account/)
    end
  end

  describe "the audit trail" do
    it "records a role change with both the old and new role" do
      expect { administration.change_role!(contributor, "auditor") }
        .to change(AuditEvent, :count).by(1)

      event = AuditEvent.order(:id).last
      expect(event.action).to eq("user.role_changed")
      expect(event.changeset).to include("from" => "contributor", "to" => "auditor")
    end

    it "records deactivation and reactivation separately" do
      administration.deactivate!(contributor)
      expect(contributor.reload.deactivated_at).to be_present

      administration.reactivate!(contributor)
      expect(contributor.reload.deactivated_at).to be_nil
      expect(AuditEvent.pluck(:action)).to include("user.deactivated", "user.reactivated")
    end

    it "does not record anything when the role is unchanged" do
      expect { administration.change_role!(contributor, "contributor") }
        .not_to change(AuditEvent, :count)
    end
  end

  it "rejects a role that is not a role" do
    expect { administration.change_role!(contributor, "superuser") }
      .to raise_error(described_class::Refused, /not a role/)
  end
end
